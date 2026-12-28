import AppKit
import SwiftUI

@MainActor
final class StudioWindowController: NSObject, NSWindowDelegate {
    let store: StudioStore
    private let onOpenShowcase: () -> Void
    private var window: NSWindow?
    private var didCompleteSession = false

    init(store: StudioStore, onOpenShowcase: @escaping () -> Void) {
        self.store = store
        self.onOpenShowcase = onOpenShowcase
        super.init()
    }

    func show() {
        if window == nil {
            makeWindow()
        }
        guard let window else { return }
        updateWindowTitle(window)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func updateWindowTitle(_ window: NSWindow? = nil) {
        guard let win = window ?? self.window else { return }
        let fileLabel = store.fileURL?.lastPathComponent ?? "Untitled Blueprint"
        if store.isAgentSession {
            win.title = "SettingsUI Studio — \(fileLabel) (AI Agent Session)"
        } else {
            win.title = "SettingsUI Studio — \(fileLabel)"
        }
    }

    private func makeWindow() {
        let root = StudioWindowView(store: store, onOpenShowcase: onOpenShowcase)
        let hosting = NSHostingController(rootView: root)
        hosting.sizingOptions = []

        let window = NSWindow(contentViewController: hosting)
        window.delegate = self
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.titleVisibility = .visible
        window.setContentSize(NSSize(width: 1360, height: 800))
        window.contentMinSize = NSSize(width: 1080, height: 660)
        window.isReleasedWhenClosed = false

        if !store.isAgentSession {
            if !window.setFrameUsingName("SettingsUIStudioWindowV1") {
                window.center()
            }
            window.setFrameAutosaveName("SettingsUIStudioWindowV1")
        } else {
            window.center()
        }
        updateWindowTitle(window)
        self.window = window
    }

    func windowWillClose(_ notification: Notification) {
        if store.isAgentSession && !didCompleteSession {
            didCompleteSession = true
            store.completeAgentSession(applied: false)
        }
    }
}
