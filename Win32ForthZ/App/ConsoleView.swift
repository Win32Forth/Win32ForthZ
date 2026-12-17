//
//  ConsoleView.swift
//  Win32ForthZ
//
//  Public domain.
//
//  64Forth-style console: protected engine output, Return commits the full
//  input line, Up/Down history, feedLine → KernelBridge.evaluate, ok(n)> .
//

import SwiftUI
import AppKit
import UniformTypeIdentifiers

extension Notification.Name {
    static let clearConsole = Notification.Name("Win32ForthZClearConsole")
    static let toolsFload = Notification.Name("Win32ForthZToolsFload")
    static let toolsChdir = Notification.Name("Win32ForthZToolsChdir")
    static let toolsViewAutoload = Notification.Name("Win32ForthZViewAutoload")
    static let toolsViewLibrary = Notification.Name("Win32ForthZViewLibrary")
    static let toolsViewDocs = Notification.Name("Win32ForthZViewDocs")
}

private let banner = "=== Win32ForthZ 0.7.0 === Dec 17, 2026 07:27 AM ===\n"

struct ConsoleView: View {
    @State private var consoleText = banner
    @State private var commandHistory: [String] = []
    @State private var historyIndex = -1
    @State private var isRecallingHistory = false
    @State private var protectedLength = 0
    @State private var protectedSnapshot = ""
    @State private var isRevertingProtectedEdit = false
    @State private var isProgrammaticConsoleAppend = false
    @State private var isHandlingReturn = false
    @State private var pinCaretRequest = 0
    @State private var consoleTextView: NSTextView?
    @FocusState private var isFocused: Bool

    private let kernel = KernelBridge.shared

    var body: some View {
        ConsoleTextView(
            text: $consoleText,
            isFocused: $isFocused,
            pinCaretRequest: $pinCaretRequest,
            editableStartUTF16: (protectedSnapshot as NSString).length,
            onReturnPressed: { handleReturnKey() },
            onHistoryUp: { recallHistory(up: true) },
            onHistoryDown: { recallHistory(up: false) },
            onTextViewReady: { textView in
                DispatchQueue.main.async {
                    consoleTextView = textView
                }
            }
        )
        .focused($isFocused)
        .onChange(of: consoleText) { oldValue, newValue in
            handleConsoleTextChange(oldValue: oldValue, newValue: newValue)
        }
        .onReceive(NotificationCenter.default.publisher(for: .clearConsole)) { _ in
            clearConsole()
        }
        .onReceive(NotificationCenter.default.publisher(for: .toolsFload)) { _ in
            showFileLoadDialog()
        }
        .onReceive(NotificationCenter.default.publisher(for: .toolsChdir)) { _ in
            showDirectoryPickDialog()
        }
        .onReceive(NotificationCenter.default.publisher(for: .toolsViewAutoload)) { _ in
            revealBundleFolder("AutoLoad")
        }
        .onReceive(NotificationCenter.default.publisher(for: .toolsViewLibrary)) { _ in
            revealBundleFolder("Library")
        }
        .onReceive(NotificationCenter.default.publisher(for: .toolsViewDocs)) { _ in
            revealBundleFolder("Docs")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(8)
        .onAppear(perform: handleAppear)
    }

    private func handleAppear() {
        isFocused = true
        pinCaretRequest += 1
        setupWorkingDirectory()
        kernel.prepare()
        kernel.onEmit = { chunk in
            self.appendEngineOutput(chunk)
        }
        kernel.onCommandLineDone = {
            if !self.consoleText.hasSuffix("\n") && !self.consoleText.hasSuffix("> ") {
                self.appendEngineOutput("\n")
            }
            let n = self.kernel.dataStackDepth
            self.appendEngineOutput("ok(\(n))> ")
        }
        kernel.onQuit = {
            DispatchQueue.main.async {
                NSApplication.shared.terminate(nil)
            }
        }
        kernel.onClearConsole = {
            self.clearConsole()
        }

        kernel.flushEmitNow()
        let cwd = FileManager.default.currentDirectoryPath
        isProgrammaticConsoleAppend = true
        consoleText += "32-bit ITC Forth on Apple Silicon. CELL = 4. tkernel image.\n"
        consoleText += "Current directory: \(cwd)\n"
        isProgrammaticConsoleAppend = false
        _ = kernel.evaluate("AUTOLOAD", announceDone: false)
        kernel.flushEmitNow()
        markProtectedThroughEndOfText()
        appendPrompt()
        keepCursorVisible(followPrompt: true)
    }

    private func setupWorkingDirectory() {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let project = home.appendingPathComponent("Documents/XCodeProjects/Win32ForthZ")
        let docs = home.appendingPathComponent("Documents")
        if fm.fileExists(atPath: project.path) {
            _ = fm.changeCurrentDirectoryPath(project.path)
        } else if fm.fileExists(atPath: docs.path) {
            _ = fm.changeCurrentDirectoryPath(docs.path)
        }
    }

    private func markProtectedThroughEndOfText() {
        protectedLength = consoleText.count
        protectedSnapshot = consoleText
    }

    private func keepCursorVisible(followPrompt: Bool = false) {
        if followPrompt {
            pinCaretRequest += 1
        }
        if let textView = consoleTextView {
            ConsoleTextView.scheduleScrollToInsertionPoint(in: textView)
        }
    }

    private func appendEngineOutput(_ chunk: String) {
        let apply = {
            self.isProgrammaticConsoleAppend = true
            self.pinCaretRequest += 1
            self.consoleText += chunk
            self.markProtectedThroughEndOfText()
            self.isProgrammaticConsoleAppend = false
            self.keepCursorVisible(followPrompt: true)
        }
        if Thread.isMainThread {
            apply()
        } else {
            DispatchQueue.main.async(execute: apply)
        }
    }

    private func appendPrompt() {
        let n = kernel.dataStackDepth
        appendEngineOutput("ok(\(n))> ")
    }

    private func clearConsole() {
        isProgrammaticConsoleAppend = true
        consoleText = ""
        markProtectedThroughEndOfText()
        isProgrammaticConsoleAppend = false
        appendPrompt()
        keepCursorVisible(followPrompt: true)
    }

    @discardableResult
    private func handleReturnKey() -> Bool {
        guard !isHandlingReturn else { return true }
        isHandlingReturn = true
        defer {
            DispatchQueue.main.async {
                isHandlingReturn = false
            }
        }
        commitUserInput()
        return true
    }

    /// Monospace cells that fit in the text view. WORDS wraps to this width.
    private func updateConsoleSize() {
        guard let textView = consoleTextView else { return }
        let font = textView.font ?? NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        let charWidth = max(font.maximumAdvancement.width, 1)
        let charHeight = max(font.boundingRectForFont.height, 1)
        let pad = (textView.textContainer?.lineFragmentPadding ?? 0) * 2
        let inset = textView.textContainerInset.width * 2
        let width = textView.bounds.width > 1
            ? textView.bounds.width
            : (textView.textContainer?.containerSize.width ?? 0)
        let usable = max(0, width - pad - inset)
        var cols = Int(usable / charWidth)
        if cols < 20 { cols = 80 }
        let scrollH = textView.enclosingScrollView?.contentSize.height ?? textView.bounds.height
        var rows = Int(scrollH / charHeight)
        if rows < 1 { rows = 24 }
        kernel.noteConsoleSize(cols: cols, rows: rows)
    }

    private func commitUserInput() {
        guard !isRecallingHistory else { return }
        updateConsoleSize()
        let userPortion = String(consoleText.dropFirst(protectedLength))
        if userPortion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            commitEmptyLine()
            return
        }
        let candidateLines = filteredCommandLines(from: userPortion, dropTrailingEmpty: false)
        if candidateLines.isEmpty {
            commitEmptyLine()
            return
        }
        finalizeCommittedInputLine()
        dispatchCandidateLines(candidateLines)
    }

    private func filteredCommandLines(from userPortion: String, dropTrailingEmpty: Bool) -> [String] {
        var lines = userPortion.components(separatedBy: .newlines)
        if dropTrailingEmpty,
           let last = lines.last,
           last.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.removeLast()
        }
        return lines
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { raw in
                let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !t.isEmpty && !t.hasPrefix("===") else { return false }
                if t.hasPrefix("ok(") || t.hasPrefix("ok>") { return false }
                return true
            }
    }

    private func finalizeCommittedInputLine() {
        pinCaretRequest += 1
        isProgrammaticConsoleAppend = true
        if !consoleText.hasSuffix("\n") {
            consoleText += "\n"
        }
        markProtectedThroughEndOfText()
        isProgrammaticConsoleAppend = false
    }

    private func commitEmptyLine() {
        isProgrammaticConsoleAppend = true
        if !consoleText.hasSuffix("\n") {
            consoleText += "\n"
        }
        markProtectedThroughEndOfText()
        isProgrammaticConsoleAppend = false
        appendPrompt()
        keepCursorVisible(followPrompt: true)
    }

    private func dispatchCandidateLines(_ candidateLines: [String]) {
        for line in candidateLines {
            commandHistory.append(line)
            if commandHistory.count > 50 {
                commandHistory.removeFirst()
            }
        }
        historyIndex = -1
        for line in candidateLines {
            _ = kernel.evaluate(line)
            markProtectedThroughEndOfText()
        }
        keepCursorVisible(followPrompt: true)
    }

    private func handleConsoleTextChange(oldValue: String, newValue: String) {
        if isRevertingProtectedEdit {
            isRevertingProtectedEdit = false
            return
        }
        if isProgrammaticConsoleAppend {
            keepCursorVisible()
            return
        }
        if newValue.count < protectedLength
            || (!protectedSnapshot.isEmpty && !newValue.hasPrefix(protectedSnapshot)) {
            isRevertingProtectedEdit = true
            consoleText = oldValue
            return
        }
        // Multi-line paste ending with a newline: commit without requiring Return.
        guard newValue.count > protectedLength else { return }
        let userPortion = String(newValue.dropFirst(protectedLength))
        let lines = userPortion.components(separatedBy: .newlines)
        guard let lastLine = lines.last else { return }
        let trimmedLast = lastLine.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedLast.isEmpty && lines.count >= 2 {
            markProtectedThroughEndOfText()
            finalizeCommittedInputLine()
            let candidateLines = filteredCommandLines(from: userPortion, dropTrailingEmpty: true)
            if candidateLines.isEmpty {
                commitEmptyLine()
            } else {
                dispatchCandidateLines(candidateLines)
            }
        }
    }

    private func recallHistory(up: Bool) {
        guard !commandHistory.isEmpty else { return }
        isRecallingHistory = true
        if up {
            if historyIndex < 0 {
                historyIndex = commandHistory.count - 1
            } else if historyIndex > 0 {
                historyIndex -= 1
            }
        } else {
            if historyIndex < 0 {
                isRecallingHistory = false
                return
            }
            historyIndex += 1
            if historyIndex >= commandHistory.count {
                historyIndex = -1
                replaceInputLine("")
                isRecallingHistory = false
                return
            }
        }
        let line = commandHistory[historyIndex]
        replaceInputLine(line)
        isRecallingHistory = false
    }

    private func replaceInputLine(_ line: String) {
        let prefix = String(consoleText.prefix(protectedLength))
        isProgrammaticConsoleAppend = true
        consoleText = prefix + line
        isProgrammaticConsoleAppend = false
        pinCaretRequest += 1
        keepCursorVisible(followPrompt: true)
    }

    private func showFileLoadDialog() {
        let panel = NSOpenPanel()
        panel.title = "FLOAD Forth Source"
        panel.message = "Select a .fth file to interpret."
        panel.prompt = "Load"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        panel.allowedContentTypes = [
            UTType(filenameExtension: "fth") ?? .plainText,
            UTType(filenameExtension: "fs") ?? .plainText,
            UTType(filenameExtension: "f") ?? .plainText,
            .plainText
        ]
        panel.begin { result in
            guard result == .OK, let url = panel.url else { return }
            DispatchQueue.main.async {
                self.kernel.loadFile(url)
            }
        }
    }

    private func showDirectoryPickDialog() {
        let panel = NSOpenPanel()
        panel.title = "CHDIR — Choose Directory"
        panel.prompt = "Choose"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        panel.begin { result in
            guard result == .OK, let url = panel.url else { return }
            DispatchQueue.main.async {
                _ = FileManager.default.changeCurrentDirectoryPath(url.path)
                self.appendEngineOutput("Current directory: \(url.path)\n")
                self.appendPrompt()
            }
        }
    }

    private func revealBundleFolder(_ name: String) {
        guard let url = Bundle.main.resourceURL?.appendingPathComponent(name),
              FileManager.default.fileExists(atPath: url.path) else {
            appendEngineOutput("? no Resources/\(name) in this app bundle\n")
            appendPrompt()
            return
        }
        NSWorkspace.shared.open(url)
    }
}
