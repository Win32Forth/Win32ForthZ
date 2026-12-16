//
//  KernelBridge.swift
//  Win32ForthZ
//
//  Public domain.
//
//  Swift ↔ 32-bit ARM64 ITC kernel. Cells are 32-bit; the host is 64-bit.
//

import Foundation
#if os(macOS)
import AppKit
#endif

@_silgen_name("kernel_init")
private func kernel_init() -> Int32

@_silgen_name("kernel_init_path")
private func kernel_init_path(_ path: UnsafePointer<CChar>?) -> Int32

@_silgen_name("kernel_eval")
private func kernel_eval(_ line: UnsafePointer<CChar>?, _ n: Int) -> Int32

@_silgen_name("kernel_data_depth")
private func kernel_data_depth() -> Int32

@_silgen_name("kernel_set_emit")
private func kernel_set_emit(_ fn: (@convention(c) (Int32) -> Void)?)

@_silgen_name("kernel_set_console_size")
private func kernel_set_console_size(_ cols: Int32, _ rows: Int32)

@_silgen_name("kernel_set_key")
private func kernel_set_key(_ fn: (@convention(c) () -> Int32)?)

@_silgen_name("kernel_set_key_q")
private func kernel_set_key_q(_ fn: (@convention(c) () -> Int32)?)

final class KernelBridge {
    static let shared = KernelBridge()

    /// Serial queue for kernel_eval (the VM is not re-entrant).
    private let forthQueue = DispatchQueue(label: "com.win32forth.Win32ForthZ.kernel")
    private var evaluating = false

    var onEmit: ((String) -> Void)?
    var onQuit: (() -> Void)?
    var onClearConsole: (() -> Void)?
    var onCommandLineDone: (() -> Void)?

    private var pendingEmit = ""
    private var emitFlushScheduled = false
    private let emitLock = NSLock()
    private var didInit = false

    var dataStackDepth: Int {
        Int(kernel_data_depth())
    }

    /// Columns and rows WORDS uses when it wraps. Call before each eval.
    func noteConsoleSize(cols: Int, rows: Int) {
        kernel_set_console_size(Int32(max(cols, 1)), Int32(max(rows, 1)))
    }

    var isEvaluating: Bool { evaluating }

    private init() {
        forthQueue.setSpecific(key: KernelBridge.queueKey, value: 1)
        kernel_set_emit(KernelBridge.emitTrampoline)
        kernel_set_key(KernelBridge.keyTrampoline)
        kernel_set_key_q(KernelBridge.keyQTrampoline)
        let r = bootKernel()
        didInit = (r == 0)
        if !didInit {
            pendingEmit += "? kernel_init failed (\(r))\n"
        }
    }

    /// Interpret one Forth line. Host intercepts BYE and CLS.
    @discardableResult
    func evaluate(_ line: String, announceDone: Bool = true) -> Int32 {
        let t = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty {
            if announceDone { onCommandLineDone?() }
            return 0
        }

        let upper = t.uppercased()
        if upper == "BYE" {
            onQuit?()
            return 0
        }
        if upper == "CLS" || upper == "PAGE" {
            onClearConsole?()
            return 0
        }

        guard didInit else {
            handleEmitString("? kernel not live\n")
            if announceDone { onCommandLineDone?() }
            return -1
        }

        if evaluating {
            handleEmitString("(busy — finish current command first)\n")
            return -3
        }
        evaluating = true
        var status: Int32 = 0
        let work = {
            status = t.withCString { ptr in
                kernel_eval(ptr, t.utf8.count)
            }
        }
        if DispatchQueue.getSpecific(key: KernelBridge.queueKey) != nil {
            work()
        } else {
            forthQueue.sync(execute: work)
        }
        flushEmitNow()
        evaluating = false
        if announceDone {
            onCommandLineDone?()
        }
        return status
    }

    /// FLOAD via tkernel INCLUDE (nested files, STATE, CATCH).
    func loadFile(_ url: URL) {
        handleEmitString("Loading \(url.lastPathComponent)\n")
        _ = evaluate("INCLUDE \(url.path)", announceDone: false)
        flushEmitNow()
        onCommandLineDone?()
    }

    /// Load bundled tkernel.img (MAP_JIT dual-map). Fallback: project build/.
    private func bootKernel() -> Int32 {
        if let url = Bundle.main.url(forResource: "tkernel", withExtension: "img") {
            return url.path.withCString { kernel_init_path($0) }
        }
        let fallback = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Documents/XCodeProjects/Win32ForthZ/build/tkernel.img")
        if FileManager.default.fileExists(atPath: fallback.path) {
            return fallback.path.withCString { kernel_init_path($0) }
        }
        return kernel_init()
    }

    func handleEmitString(_ s: String) {
        guard !s.isEmpty else { return }
        emitLock.lock()
        pendingEmit.append(s)
        scheduleFlushLocked()
        emitLock.unlock()
    }

    private func scheduleFlushLocked() {
        guard onEmit != nil else { return }
        guard !emitFlushScheduled else { return }
        emitFlushScheduled = true
        DispatchQueue.main.async { [weak self] in
            self?.flushEmitNow()
        }
    }

    func flushEmitNow() {
        emitLock.lock()
        let chunk = pendingEmit
        pendingEmit = ""
        emitFlushScheduled = false
        emitLock.unlock()
        guard !chunk.isEmpty else { return }
        let sink = onEmit
        if let sink {
            if Thread.isMainThread {
                sink(chunk)
            } else {
                DispatchQueue.main.async { sink(chunk) }
            }
        }
    }

    private static let queueKey = DispatchSpecificKey<UInt8>()

    private func installQueueKey() {
        forthQueue.setSpecific(key: KernelBridge.queueKey, value: 1)
    }

    fileprivate func receiveEmitByte(_ c: Int32) {
        let u = UInt32(bitPattern: c) & 0xFF
        guard let scalar = UnicodeScalar(u) else { return }
        emitLock.lock()
        pendingEmit.append(Character(scalar))
        emitLock.unlock()
    }

    private static let emitTrampoline: @convention(c) (Int32) -> Void = { c in
        KernelBridge.shared.receiveEmitByte(c)
    }

    /// KEY is not interactive yet; return −1 (no key).
    private static let keyTrampoline: @convention(c) () -> Int32 = { -1 }

    private static let keyQTrampoline: @convention(c) () -> Int32 = { 0 }
}

extension KernelBridge {
    /// Call once after `shared` is first touched so nested eval on forthQueue is detected.
    func prepare() {
        installQueueKey()
    }
}
