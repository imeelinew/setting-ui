import AppKit

@main
enum SettingsUIApp {
    @MainActor private static let delegate = AppDelegate()

    @MainActor
    static func main() {
        let application = NSApplication.shared
        application.setActivationPolicy(.regular)
        application.delegate = delegate
        application.run()
    }
}

private struct LaunchConfig {
    let designFileURL: URL?
    let sessionResultURL: URL?
    let launchShowcaseOnly: Bool

    static func parse(arguments: [String] = CommandLine.arguments) -> LaunchConfig {
        var designPath: String?
        var sessionPath: String?
        var showcaseOnly = false

        var i = 1
        while i < arguments.count {
            let arg = arguments[i]
            switch arg {
            case "--design":
                if i + 1 < arguments.count {
                    designPath = arguments[i + 1]
                    i += 1
                }
            case "--session":
                if i + 1 < arguments.count {
                    sessionPath = arguments[i + 1]
                    i += 1
                }
            case "--showcase":
                showcaseOnly = true
            default:
                break
            }
            i += 1
        }

        return LaunchConfig(
            designFileURL: designPath.map { URL(fileURLWithPath: $0).standardizedFileURL },
            sessionResultURL: sessionPath.map { URL(fileURLWithPath: $0).standardizedFileURL },
            launchShowcaseOnly: showcaseOnly
        )
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate {
    private let launchConfig = LaunchConfig.parse()
    private let settings = DemoSettings()
    private lazy var showcaseController = SettingsWindowController(settings: settings)
    private lazy var studioStore: StudioStore = makeInitialStudioStore()
    private lazy var studioController = StudioWindowController(
        store: studioStore,
        onOpenShowcase: { [weak self] in
            self?.showcaseController.show(tab: .general)
        }
    )

    private lazy var applicationMenu = ApplicationMenu(
        onShowStudio: { [weak self] in
            self?.studioController.show()
        },
        onShowSettings: { [weak self] tab in
            self?.showcaseController.show(tab: tab)
        },
        onCheckForUpdates: { [weak self] in
            self?.showcaseController.show(tab: .general)
            self?.settings.checkForUpdates()
        },
        onOpenBlueprint: { [weak self] in
            self?.studioController.show()
            self?.studioStore.openBlueprintPanel()
            self?.studioController.updateWindowTitle()
        },
        onSaveBlueprint: { [weak self] saveAs in
            _ = self?.studioStore.saveBlueprint(forcePanel: saveAs)
            self?.studioController.updateWindowTitle()
        },
        onTogglePreviewMode: { [weak self] in
            guard let self else { return }
            self.studioStore.mode = (self.studioStore.mode == .design) ? .preview : .design
        },
        onOpenHandoff: { [weak self] in
            self?.studioController.show()
            self?.studioStore.showingHandoffSheet = true
        },
        onStudioUndo: { [weak self] in
            self?.studioStore.undo()
        },
        onStudioRedo: { [weak self] in
            self?.studioStore.redo()
        }
    )

    func applicationDidFinishLaunching(_ notification: Notification) {
        settings.appearance.apply()
        applicationMenu.install()

        if !studioStore.isAgentSession {
            GlobalHotkeyManager.shared.start(shortcut: AppShortcutSlot.showWindow.shortcut) { [weak self] in
                self?.showcaseController.show()
            }
        }

        if launchConfig.launchShowcaseOnly {
            showcaseController.show(tab: .general)
        } else {
            studioController.show()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let jsonURL = urls.first(where: { $0.pathExtension.lowercased() == "json" }) else { return }
        studioController.show()
        studioStore.loadBlueprint(from: jsonURL)
        studioController.updateWindowTitle()
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication, hasVisibleWindows flag: Bool
    ) -> Bool {
        if !flag {
            if launchConfig.launchShowcaseOnly {
                showcaseController.show()
            } else {
                studioController.show()
            }
        }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        studioStore.isAgentSession
    }

    private func makeInitialStudioStore() -> StudioStore {
        let session: AgentSessionContext? = {
            guard let bpURL = launchConfig.designFileURL,
                  let resURL = launchConfig.sessionResultURL
            else { return nil }
            return AgentSessionContext(blueprintURL: bpURL, sessionResultURL: resURL)
        }()

        if let fileURL = launchConfig.designFileURL {
            if let data = try? Data(contentsOf: fileURL),
               let decoded = try? SettingsBlueprint.decode(from: data)
            {
                return StudioStore(blueprint: decoded, fileURL: fileURL, agentSession: session)
            }
            let starter = BlueprintPreset.standardApp.makeBlueprint()
            if let text = try? starter.encodedJSONString() {
                try? FileManager.default.createDirectory(
                    at: fileURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try? Data(text.utf8).write(to: fileURL, options: .atomic)
            }
            return StudioStore(blueprint: starter, fileURL: fileURL, agentSession: session)
        }

        return StudioStore(blueprint: BlueprintPreset.fullReference.makeBlueprint())
    }
}
