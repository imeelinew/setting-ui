import AppKit

/// Installs the standard macOS menu bar so the Studio window, reference settings window,
/// and AppKit field editors support full application, file, edit, studio, window, and help menus.
@MainActor
final class ApplicationMenu: NSObject {
    private static let repositoryURL = URL(string: "https://github.com/imeelinew/setting-ui")!

    private let onShowStudio: () -> Void
    private let onShowSettings: (SettingsTab) -> Void
    private let onCheckForUpdates: () -> Void
    private let onOpenBlueprint: () -> Void
    private let onSaveBlueprint: (Bool) -> Void
    private let onTogglePreviewMode: () -> Void
    private let onOpenHandoff: () -> Void
    private let onStudioUndo: () -> Void
    private let onStudioRedo: () -> Void

    init(
        onShowStudio: @escaping () -> Void,
        onShowSettings: @escaping (SettingsTab) -> Void,
        onCheckForUpdates: @escaping () -> Void,
        onOpenBlueprint: @escaping () -> Void,
        onSaveBlueprint: @escaping (Bool) -> Void,
        onTogglePreviewMode: @escaping () -> Void,
        onOpenHandoff: @escaping () -> Void,
        onStudioUndo: @escaping () -> Void,
        onStudioRedo: @escaping () -> Void
    ) {
        self.onShowStudio = onShowStudio
        self.onShowSettings = onShowSettings
        self.onCheckForUpdates = onCheckForUpdates
        self.onOpenBlueprint = onOpenBlueprint
        self.onSaveBlueprint = onSaveBlueprint
        self.onTogglePreviewMode = onTogglePreviewMode
        self.onOpenHandoff = onOpenHandoff
        self.onStudioUndo = onStudioUndo
        self.onStudioRedo = onStudioRedo
        super.init()
    }

    func install() {
        func hideAutoIcon(_ item: NSMenuItem) {
            if #available(macOS 27.0, *) {
                item.preferredImageVisibility = .hidden
            }
        }

        @discardableResult
        func add(
            _ title: String, action: Selector?, key: String? = nil, to menu: NSMenu,
            target: AnyObject? = nil, modifiers: NSEvent.ModifierFlags = .command
        ) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key ?? "")
            item.target = target
            item.keyEquivalentModifierMask = modifiers
            hideAutoIcon(item)
            menu.addItem(item)
            return item
        }

        let mainMenu = NSMenu()
        let appMenu = NSMenu(title: "SettingsUI")
        let fileMenu = NSMenu(title: "File")
        let editMenu = NSMenu(title: "Edit")
        let studioMenu = NSMenu(title: "Studio")
        let windowMenu = NSMenu(title: "Window")
        let helpMenu = NSMenu(title: "Help")

        for menu in [appMenu, fileMenu, editMenu, studioMenu, windowMenu, helpMenu] {
            let item = NSMenuItem()
            item.submenu = menu
            mainMenu.addItem(item)
        }

        // Application
        add("About SettingsUI", action: #selector(about(_:)), to: appMenu, target: self)
        appMenu.addItem(.separator())
        add("Check for Updates…", action: #selector(checkForUpdates(_:)), to: appMenu, target: self)
        appMenu.addItem(.separator())
        add("Reference Showcase…", action: #selector(openSettings(_:)), key: ",", to: appMenu, target: self)
        add("Blueprint Studio", action: #selector(openStudio(_:)), key: "d", to: appMenu, target: self, modifiers: [.command, .shift])
        appMenu.addItem(.separator())

        let servicesMenu = NSMenu(title: "Services")
        let servicesItem = add("Services", action: nil, to: appMenu)
        servicesItem.submenu = servicesMenu
        appMenu.addItem(.separator())

        add("Hide SettingsUI", action: #selector(NSApplication.hide(_:)), key: "h", to: appMenu, target: NSApp)
        add(
            "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), key: "h",
            to: appMenu, target: NSApp, modifiers: [.command, .option])
        add(
            "Show All", action: #selector(NSApplication.unhideAllApplications(_:)),
            to: appMenu, target: NSApp)
        appMenu.addItem(.separator())
        add("Quit SettingsUI", action: #selector(NSApplication.terminate(_:)), key: "q", to: appMenu, target: NSApp)

        // File
        add("Open Blueprint…", action: #selector(openBlueprint(_:)), key: "o", to: fileMenu, target: self)
        add("Save Blueprint", action: #selector(saveBlueprint(_:)), key: "s", to: fileMenu, target: self)
        add(
            "Save Blueprint As…", action: #selector(saveBlueprintAs(_:)), key: "s", to: fileMenu,
            target: self, modifiers: [.command, .shift])
        fileMenu.addItem(.separator())
        add("Hand Off to AI Agent…", action: #selector(openHandoff(_:)), key: "e", to: fileMenu, target: self)
        fileMenu.addItem(.separator())
        add("Close", action: #selector(NSWindow.performClose(_:)), key: "w", to: fileMenu)

        // Edit
        add("Undo", action: #selector(smartUndo(_:)), key: "z", to: editMenu, target: self)
        add(
            "Redo", action: #selector(smartRedo(_:)), key: "z", to: editMenu,
            target: self, modifiers: [.command, .shift])
        editMenu.addItem(.separator())
        add("Cut", action: #selector(NSText.cut(_:)), key: "x", to: editMenu)
        add("Copy", action: #selector(NSText.copy(_:)), key: "c", to: editMenu)
        add("Paste", action: #selector(NSText.paste(_:)), key: "v", to: editMenu)
        editMenu.addItem(.separator())
        add("Select All", action: #selector(NSText.selectAll(_:)), key: "a", to: editMenu)

        // Studio
        add("Toggle Design / Preview", action: #selector(togglePreviewMode(_:)), key: "p", to: studioMenu, target: self)
        add("Hand Off to AI Agent…", action: #selector(openHandoff(_:)), to: studioMenu, target: self)
        studioMenu.addItem(.separator())
        add("Open Reference Showcase", action: #selector(openSettings(_:)), to: studioMenu, target: self)

        // Window
        add("Minimize", action: #selector(NSWindow.performMiniaturize(_:)), key: "m", to: windowMenu)
        windowMenu.addItem(.separator())
        add(
            "Bring All to Front", action: #selector(NSApplication.arrangeInFront(_:)),
            to: windowMenu, target: NSApp)

        // Help
        add("Source Repository", action: #selector(openRepository(_:)), to: helpMenu, target: self)

        NSApp.mainMenu = mainMenu
        NSApp.servicesMenu = servicesMenu
        NSApp.windowsMenu = windowMenu
        NSApp.helpMenu = helpMenu
    }

    @objc private func openStudio(_ sender: Any?) { onShowStudio() }
    @objc private func about(_ sender: Any?) { onShowSettings(.about) }
    @objc private func checkForUpdates(_ sender: Any?) { onCheckForUpdates() }
    @objc private func openSettings(_ sender: Any?) { onShowSettings(.general) }
    @objc private func openBlueprint(_ sender: Any?) { onOpenBlueprint() }
    @objc private func saveBlueprint(_ sender: Any?) { onSaveBlueprint(false) }
    @objc private func saveBlueprintAs(_ sender: Any?) { onSaveBlueprint(true) }
    @objc private func togglePreviewMode(_ sender: Any?) { onTogglePreviewMode() }
    @objc private func openHandoff(_ sender: Any?) { onOpenHandoff() }
    @objc private func openRepository(_ sender: Any?) { NSWorkspace.shared.open(Self.repositoryURL) }

    @objc private func smartUndo(_ sender: Any?) {
        if NSApp.keyWindow?.firstResponder is NSTextView {
            NSApp.sendAction(Selector(("undo:")), to: nil, from: sender)
        } else {
            onStudioUndo()
        }
    }

    @objc private func smartRedo(_ sender: Any?) {
        if NSApp.keyWindow?.firstResponder is NSTextView {
            NSApp.sendAction(Selector(("redo:")), to: nil, from: sender)
        } else {
            onStudioRedo()
        }
    }
}
