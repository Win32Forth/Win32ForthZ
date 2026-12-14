//
//  Win32ForthZApp.swift
//  Win32ForthZ
//
//  Public domain.
//

import SwiftUI
import AppKit

final class Win32ForthZAppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct Win32ForthZApp: App {
    @NSApplicationDelegateAdaptor(Win32ForthZAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("FLOAD…") {
                    NotificationCenter.default.post(name: .toolsFload, object: nil)
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])

                Button("CHDIR…") {
                    NotificationCenter.default.post(name: .toolsChdir, object: nil)
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .saveItem) { }
            CommandMenu("Tools") {
                Button("CLS") {
                    NotificationCenter.default.post(name: .clearConsole, object: nil)
                }
                .keyboardShortcut("k", modifiers: [.command])

                Button("FLOAD…") {
                    NotificationCenter.default.post(name: .toolsFload, object: nil)
                }
                Button("CHDIR…") {
                    NotificationCenter.default.post(name: .toolsChdir, object: nil)
                }
                Divider()
                Button("Show AutoLoad Folder") {
                    NotificationCenter.default.post(name: .toolsViewAutoload, object: nil)
                }
                Button("Show Library Folder") {
                    NotificationCenter.default.post(name: .toolsViewLibrary, object: nil)
                }
                Button("Show Docs Folder") {
                    NotificationCenter.default.post(name: .toolsViewDocs, object: nil)
                }
            }
        }
    }
}
