import AppKit

/// Installs the standard macOS menu bar so the settings window and AppKit field editors
/// support full application, file, edit, window, and help responder chains.
@MainActor
final class ApplicationMenu: NSObject {
    private static let repositoryURL = URL(string: "https://example.com/settings-ui")!

    private let onShowSettings: (SettingsTab) -> Void
    private let onCheckForUpdates: () -> Void

    init(
        onShowSettings: @escaping (SettingsTab) -> Void,
        onCheckForUpdates: @escaping () -> Void
    ) {
        self.onShowSettings = onShowSettings
        self.onCheckForUpdates = onCheckForUpdates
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
        let windowMenu = NSMenu(title: "Window")
        let helpMenu = NSMenu(title: "Help")

        for menu in [appMenu, fileMenu, editMenu, windowMenu, helpMenu] {
            let item = NSMenuItem()
            item.submenu = menu
            mainMenu.addItem(item)
        }

        // Application
        add("About SettingsUI", action: #selector(about(_:)), to: appMenu, target: self)
        appMenu.addItem(.separator())
        add("Check for Updates…", action: #selector(checkForUpdates(_:)), to: appMenu, target: self)
        appMenu.addItem(.separator())
        add("Settings…", action: #selector(openSettings(_:)), key: ",", to: appMenu, target: self)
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
        add("Close", action: #selector(NSWindow.performClose(_:)), key: "w", to: fileMenu)

        // Edit
        add("Undo", action: Selector(("undo:")), key: "z", to: editMenu)
        add("Redo", action: Selector(("redo:")), key: "z", to: editMenu, modifiers: [.command, .shift])
        editMenu.addItem(.separator())
        add("Cut", action: #selector(NSText.cut(_:)), key: "x", to: editMenu)
        add("Copy", action: #selector(NSText.copy(_:)), key: "c", to: editMenu)
        add("Paste", action: #selector(NSText.paste(_:)), key: "v", to: editMenu)
        editMenu.addItem(.separator())
        add("Select All", action: #selector(NSText.selectAll(_:)), key: "a", to: editMenu)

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

    @objc private func about(_ sender: Any?) { onShowSettings(.about) }
    @objc private func checkForUpdates(_ sender: Any?) { onCheckForUpdates() }
    @objc private func openSettings(_ sender: Any?) { onShowSettings(.general) }
    @objc private func openRepository(_ sender: Any?) { NSWorkspace.shared.open(Self.repositoryURL) }
}
