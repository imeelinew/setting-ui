import Foundation

enum BlueprintPreset: String, CaseIterable, Identifiable, Sendable {
    case fullReference = "Full Reference Kit"
    case standardApp = "Standard Mac App"
    case menuBarUtility = "Menu Bar Utility"
    case blank = "Minimal Starter"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .fullReference: return "All 6 SettingsUI tabs & Liquid Glass controls"
        case .standardApp: return "General, Appearance, Shortcuts, About"
        case .menuBarUtility: return "General, Hotkeys, Privacy, About"
        case .blank: return "Single General tab ready to build"
        }
    }

    func makeBlueprint() -> SettingsBlueprint {
        switch self {
        case .fullReference:
            return Self.fullReferenceBlueprint()
        case .standardApp:
            return Self.standardAppBlueprint()
        case .menuBarUtility:
            return Self.menuBarUtilityBlueprint()
        case .blank:
            return Self.blankBlueprint()
        }
    }

    static func fullReferenceBlueprint() -> SettingsBlueprint {
        SettingsBlueprint(
            schemaVersion: 1,
            appName: "SettingsUI",
            window: .init(width: 780, height: 560),
            agentContext: "Native macOS 27 (Tahoe) settings window using @Observable settings state and SettingsUI Liquid Glass controls.",
            tabs: [
                BlueprintTab(
                    id: "general",
                    title: "General",
                    group: 0,
                    symbol: "gearshape.fill",
                    badgePreset: .slate,
                    sections: [
                        BlueprintSection(
                            id: "general-updates",
                            title: nil,
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "updateBanner",
                                    type: .updateBanner,
                                    title: "Software Updates",
                                    bindingKey: "settings.updateChannel",
                                    agentNote: "Connect Check Now and Release Channel to app updater (e.g. Sparkle).",
                                    options: ["Stable", "Beta"],
                                    defaultOption: "Stable",
                                    sheetItems: [
                                        BlueprintSheetToggle(
                                            id: "autoCheckUpdates",
                                            title: "Automatically check for updates",
                                            defaultBool: true,
                                            bindingKey: "settings.automaticallyChecksForUpdates"
                                        ),
                                        BlueprintSheetToggle(
                                            id: "autoDownloadUpdates",
                                            title: "Download new updates when available",
                                            description: "Installs on next launch",
                                            defaultBool: false,
                                            enabledWhen: "autoCheckUpdates",
                                            bindingKey: "settings.automaticallyDownloadsUpdates"
                                        ),
                                    ]
                                ),
                            ]
                        ),
                        BlueprintSection(
                            id: "general-toggles",
                            title: "Toggles",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "plainToggle",
                                    type: .toggle,
                                    title: "Switch",
                                    bindingKey: "settings.plainToggle",
                                    defaultBool: false
                                ),
                                BlueprintItem(
                                    id: "parentToggle",
                                    type: .toggle,
                                    title: "Described Switch",
                                    description: "Controls the dependent switch below",
                                    bindingKey: "settings.parentToggle",
                                    defaultBool: true
                                ),
                                BlueprintItem(
                                    id: "dependentToggle",
                                    type: .toggle,
                                    title: "Dependent Switch",
                                    enabledWhen: "parentToggle",
                                    bindingKey: "settings.dependentToggle",
                                    defaultBool: true
                                ),
                            ]
                        ),
                        BlueprintSection(
                            id: "general-segmented",
                            title: "Segmented Control",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "segmentOption",
                                    type: .segmented,
                                    title: "Liquid Glass Lens",
                                    bindingKey: "settings.segmentOption",
                                    options: ["Compact", "Balanced", "Comfortable"],
                                    defaultOption: "Compact"
                                ),
                            ]
                        ),
                    ]
                ),
                BlueprintTab(
                    id: "appearance",
                    title: "Appearance",
                    group: 0,
                    symbol: "paintpalette.fill",
                    badgePreset: .pink,
                    sections: [
                        BlueprintSection(
                            id: "appearance-scheme",
                            title: "Color Scheme",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "colorScheme",
                                    type: .appearanceCards,
                                    title: "Color Scheme",
                                    bindingKey: "settings.appearance",
                                    agentNote: "Apply to NSApp.appearance (.system / .light / .dark).",
                                    defaultOption: "system"
                                ),
                            ]
                        ),
                        BlueprintSection(
                            id: "appearance-slider",
                            title: "Detent Slider",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "sliderEnabled",
                                    type: .toggle,
                                    title: "Enabled",
                                    bindingKey: "settings.sliderEnabled",
                                    defaultBool: true
                                ),
                                BlueprintItem(
                                    id: "detentValue",
                                    type: .detentSlider,
                                    title: "Magnetic Detent",
                                    enabledWhen: "sliderEnabled",
                                    bindingKey: "settings.detentValue",
                                    defaultValue: 0.5,
                                    detent: 0.5
                                ),
                            ]
                        ),
                        BlueprintSection(
                            id: "appearance-badge",
                            title: "Badged Row",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "badgedToggle",
                                    type: .badgedToggle,
                                    title: "Gradient Badge",
                                    bindingKey: "settings.badgedToggle",
                                    defaultBool: true,
                                    symbol: "bell.fill",
                                    badgePreset: .orange
                                ),
                            ]
                        ),
                    ]
                ),
                BlueprintTab(
                    id: "shortcuts",
                    title: "Shortcuts",
                    group: 1,
                    symbol: "command",
                    badgePreset: .indigo,
                    sections: [
                        BlueprintSection(
                            id: "shortcuts-global",
                            title: "Global",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "showWindowShortcut",
                                    type: .shortcut,
                                    title: "Global Hotkey",
                                    bindingKey: "shortcuts.showWindow",
                                    agentNote: "Register with Carbon GlobalHotkeyManager.",
                                    shortcutScope: .global,
                                    defaultShortcut: "⌥Space"
                                ),
                            ]
                        ),
                        BlueprintSection(
                            id: "shortcuts-local",
                            title: "Local",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "quickActionShortcut",
                                    type: .shortcut,
                                    title: "Local Binding",
                                    bindingKey: "shortcuts.quickAction",
                                    shortcutScope: .local,
                                    defaultShortcut: "⌘K"
                                ),
                            ]
                        ),
                    ]
                ),
                BlueprintTab(
                    id: "storage",
                    title: "Storage",
                    group: 2,
                    symbol: "internaldrive.fill",
                    badgePreset: .mint,
                    sections: [
                        BlueprintSection(
                            id: "storage-bar",
                            title: "Capacity Bar",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "storageUsage",
                                    type: .storageBar,
                                    title: "Storage Used",
                                    bindingKey: "settings.storage",
                                    primaryCategoryLabel: "Media",
                                    primaryCategoryMB: 148,
                                    secondaryCategoryLabel: "Database & Index",
                                    secondaryCategoryMB: 42,
                                    itemCount: 1284
                                ),
                            ]
                        ),
                        BlueprintSection(
                            id: "storage-retention",
                            title: "Step Slider",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "retentionPeriod",
                                    type: .stepSlider,
                                    title: "Deferred Commit",
                                    bindingKey: "settings.retention",
                                    agentNote: "Only prompt confirmation when moving to a shorter retention period.",
                                    options: ["1 Day", "1 Week", "1 Month", "3 Months", "1 Year", "Forever"],
                                    defaultOption: "3 Months",
                                    confirmOnDecrease: true,
                                    confirmation: BlueprintConfirmation(
                                        title: "Reduce retention period?",
                                        message: "Entries older than this period will be removed permanently.",
                                        confirmLabel: "Delete and Change",
                                        destructive: true
                                    )
                                ),
                            ]
                        ),
                        BlueprintSection(
                            id: "storage-clear",
                            title: "Destructive Action",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "clearStorage",
                                    type: .actionButton,
                                    title: "State Machine",
                                    bindingKey: "settings.clearStorageData",
                                    buttonLabel: "Clear…",
                                    destructive: true,
                                    confirmation: BlueprintConfirmation(
                                        title: "Clear local data?",
                                        message: "This action cannot be undone.",
                                        confirmLabel: "Clear Data",
                                        destructive: true
                                    )
                                ),
                            ]
                        ),
                    ]
                ),
                BlueprintTab(
                    id: "privacy",
                    title: "Privacy",
                    group: 2,
                    symbol: "hand.raised.fill",
                    badgePreset: .blue,
                    sections: [
                        BlueprintSection(
                            id: "privacy-apps",
                            title: "Application List",
                            footer: "Selected applications are excluded automatically.",
                            items: [
                                BlueprintItem(
                                    id: "ignoredApps",
                                    type: .appList,
                                    title: "Application List",
                                    bindingKey: "settings.ignoredApps",
                                    sampleApps: ["com.apple.keychainaccess", "com.apple.Passwords"]
                                ),
                            ]
                        ),
                    ]
                ),
                BlueprintTab(
                    id: "about",
                    title: "About",
                    group: 3,
                    symbol: "info.circle.fill",
                    badgePreset: .cyan,
                    sections: [
                        BlueprintSection(
                            id: "about-header",
                            title: nil,
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "appInfo",
                                    type: .aboutHeader,
                                    title: "SettingsUI",
                                    versionText: "1.0.0 (1)"
                                ),
                            ]
                        ),
                        BlueprintSection(
                            id: "about-links",
                            title: "Links",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "repoLink",
                                    type: .linkRow,
                                    title: "External Link",
                                    buttonLabel: "example.com/settings-ui",
                                    url: "https://example.com/settings-ui"
                                ),
                            ]
                        ),
                    ]
                ),
            ]
        )
    }

    static func standardAppBlueprint() -> SettingsBlueprint {
        SettingsBlueprint(
            schemaVersion: 1,
            appName: "MyApp",
            window: .init(width: 780, height: 560),
            agentContext: "Standard macOS app settings window.",
            tabs: [
                BlueprintTab(
                    id: "general",
                    title: "General",
                    group: 0,
                    symbol: "gearshape.fill",
                    badgePreset: .slate,
                    sections: [
                        BlueprintSection(
                            id: "gen-startup",
                            title: "Startup",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "launchAtLogin",
                                    type: .toggle,
                                    title: "Launch at login",
                                    bindingKey: "settings.launchAtLogin",
                                    agentNote: "Bind to SMAppService.mainApp.",
                                    defaultBool: true
                                ),
                                BlueprintItem(
                                    id: "showMenuBar",
                                    type: .toggle,
                                    title: "Show menu bar icon",
                                    description: "Keep quick controls accessible from the menu bar",
                                    bindingKey: "settings.showMenuBarIcon",
                                    defaultBool: true
                                ),
                            ]
                        ),
                        BlueprintSection(
                            id: "gen-layout",
                            title: "Interface",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "density",
                                    type: .segmented,
                                    title: "Density",
                                    bindingKey: "settings.density",
                                    options: ["Compact", "Balanced", "Comfortable"],
                                    defaultOption: "Balanced"
                                ),
                            ]
                        ),
                    ]
                ),
                BlueprintTab(
                    id: "appearance",
                    title: "Appearance",
                    group: 0,
                    symbol: "paintpalette.fill",
                    badgePreset: .pink,
                    sections: [
                        BlueprintSection(
                            id: "app-theme",
                            title: "Theme",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "colorScheme",
                                    type: .appearanceCards,
                                    title: "Color Scheme",
                                    bindingKey: "settings.appearance",
                                    defaultOption: "system"
                                ),
                            ]
                        ),
                    ]
                ),
                BlueprintTab(
                    id: "shortcuts",
                    title: "Shortcuts",
                    group: 1,
                    symbol: "command",
                    badgePreset: .indigo,
                    sections: [
                        BlueprintSection(
                            id: "sc-global",
                            title: "Global",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "toggleApp",
                                    type: .shortcut,
                                    title: "Toggle Window",
                                    bindingKey: "shortcuts.toggleWindow",
                                    shortcutScope: .global,
                                    defaultShortcut: "⌥Space"
                                ),
                            ]
                        ),
                    ]
                ),
                BlueprintTab(
                    id: "about",
                    title: "About",
                    group: 2,
                    symbol: "info.circle.fill",
                    badgePreset: .cyan,
                    sections: [
                        BlueprintSection(
                            id: "about-main",
                            title: nil,
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "aboutHeader",
                                    type: .aboutHeader,
                                    title: "MyApp",
                                    versionText: "1.0.0 (1)"
                                ),
                            ]
                        ),
                    ]
                ),
            ]
        )
    }

    static func menuBarUtilityBlueprint() -> SettingsBlueprint {
        SettingsBlueprint(
            schemaVersion: 1,
            appName: "QuickClip",
            window: .init(width: 780, height: 560),
            agentContext: "Lightweight menu bar utility with global hotkey, sound feedback, and privacy exclusions.",
            tabs: [
                BlueprintTab(
                    id: "general",
                    title: "General",
                    group: 0,
                    symbol: "gearshape.fill",
                    badgePreset: .slate,
                    sections: [
                        BlueprintSection(
                            id: "mb-updates",
                            title: nil,
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "updates",
                                    type: .updateBanner,
                                    title: "Software Updates",
                                    options: ["Stable", "Beta"],
                                    defaultOption: "Stable",
                                    sheetItems: [
                                        BlueprintSheetToggle(id: "autoCheck", title: "Automatically check for updates", defaultBool: true),
                                    ]
                                ),
                            ]
                        ),
                        BlueprintSection(
                            id: "mb-behavior",
                            title: "Behavior",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "launchAtLogin",
                                    type: .toggle,
                                    title: "Start at login",
                                    bindingKey: "settings.launchAtLogin",
                                    defaultBool: true
                                ),
                                BlueprintItem(
                                    id: "soundEnabled",
                                    type: .toggle,
                                    title: "Play sound effects",
                                    bindingKey: "settings.soundEnabled",
                                    defaultBool: true
                                ),
                                BlueprintItem(
                                    id: "soundVolume",
                                    type: .detentSlider,
                                    title: "Sound Volume",
                                    enabledWhen: "soundEnabled",
                                    bindingKey: "settings.soundVolume",
                                    defaultValue: 0.5,
                                    detent: 0.5
                                ),
                            ]
                        ),
                    ]
                ),
                BlueprintTab(
                    id: "shortcuts",
                    title: "Shortcuts",
                    group: 1,
                    symbol: "command",
                    badgePreset: .indigo,
                    sections: [
                        BlueprintSection(
                            id: "mb-sc",
                            title: "Global",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "openPanel",
                                    type: .shortcut,
                                    title: "Open Quick Panel",
                                    bindingKey: "shortcuts.openPanel",
                                    shortcutScope: .global,
                                    defaultShortcut: "⇧⌘V"
                                ),
                            ]
                        ),
                    ]
                ),
                BlueprintTab(
                    id: "privacy",
                    title: "Privacy",
                    group: 1,
                    symbol: "hand.raised.fill",
                    badgePreset: .blue,
                    sections: [
                        BlueprintSection(
                            id: "mb-ignored",
                            title: "Ignored Applications",
                            footer: "Items copied from these apps are never stored.",
                            items: [
                                BlueprintItem(
                                    id: "ignoredApps",
                                    type: .appList,
                                    title: "Ignored Applications",
                                    bindingKey: "settings.ignoredApps",
                                    sampleApps: ["com.apple.keychainaccess", "com.apple.Passwords"]
                                ),
                            ]
                        ),
                    ]
                ),
            ]
        )
    }

    static func blankBlueprint() -> SettingsBlueprint {
        SettingsBlueprint(
            schemaVersion: 1,
            appName: "MyApp",
            window: .init(width: 780, height: 560),
            tabs: [
                BlueprintTab(
                    id: "general",
                    title: "General",
                    group: 0,
                    symbol: "gearshape.fill",
                    badgePreset: .slate,
                    sections: [
                        BlueprintSection(
                            id: "section-1",
                            title: "General",
                            footer: nil,
                            items: [
                                BlueprintItem(
                                    id: "launchAtLogin",
                                    type: .toggle,
                                    title: "Launch at login",
                                    defaultBool: true
                                ),
                            ]
                        ),
                    ]
                ),
            ]
        )
    }
}
