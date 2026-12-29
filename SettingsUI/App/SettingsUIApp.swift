import AppKit

@main
enum SettingsUIApp {
    static let repositoryURL = URL(string: "https://github.com/imeelinew/setting-ui")!
    @MainActor private static let delegate = AppDelegate()

    @MainActor
    static func main() {
        let application = NSApplication.shared
        application.setActivationPolicy(.regular)
        application.delegate = delegate
        application.run()
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = DemoSettings()
    private lazy var windowController = SettingsWindowController(settings: settings)
    private lazy var applicationMenu = ApplicationMenu(
        onShowSettings: { [weak self] tab in
            self?.windowController.show(tab: tab)
        },
        onCheckForUpdates: { [weak self] in
            self?.windowController.show(tab: .general)
            self?.settings.checkForUpdates()
        }
    )

    func applicationDidFinishLaunching(_ notification: Notification) {
        settings.appearance.apply()
        applicationMenu.install()
        GlobalHotkeyManager.shared.start(shortcut: AppShortcutSlot.showWindow.shortcut) { [weak self] in
            self?.windowController.show()
        }
        windowController.show(tab: .general)
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication, hasVisibleWindows flag: Bool
    ) -> Bool {
        windowController.show()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
