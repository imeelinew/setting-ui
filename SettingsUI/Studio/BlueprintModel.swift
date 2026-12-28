import SwiftUI

// MARK: - Canonical Blueprint IR (Shared by Human Visual Studio & AI Agents)

struct SettingsBlueprint: Codable, Equatable, Sendable {
    var schemaVersion: Int = 1
    var appName: String = "MyApp"
    var window: BlueprintWindowSpec = .init()
    var agentContext: String? = nil
    var tabs: [BlueprintTab]

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    static let decoder = JSONDecoder()

    func encodedJSONString() throws -> String {
        let data = try Self.encoder.encode(self)
        return String(decoding: data, as: UTF8.self) + "\n"
    }

    static func decode(from data: Data) throws -> SettingsBlueprint {
        try decoder.decode(SettingsBlueprint.self, from: data)
    }

    /// Generates an AI-ready handoff bundle containing explicit instructions, skill reference, and JSON blueprint.
    func agentHandoffPrompt(blueprintPath: String? = nil) -> String {
        let json = (try? encodedJSONString()) ?? "{}"
        let pathLine = blueprintPath.map { "Blueprint file: `\($0)`\n\n" } ?? ""
        return """
        Implement this macOS 27 (Tahoe) Settings window using the `macos-settings-ui` skill (`skills/macos-settings-ui/SKILL.md`) and the `SettingsUI/Shell/` + `SettingsUI/Controls/` components directly.

        \(pathLine)Follow every tab, sidebar group, badge preset, section, control type, `enabledWhen` dependency, `confirmation`, `bindingKey`, and `agentNote` in the blueprint below. Never substitute stock `.segmented` pickers for `LiquidGlassSegmentedPicker` or stock SwiftUI sliders for `MagneticDetentSlider` / `GlassStepSlider`.

        ```json
        \(json.trimmingCharacters(in: .whitespacesAndNewlines))
        ```
        """
    }
}

struct BlueprintWindowSpec: Codable, Equatable, Sendable {
    var width: Double = 780
    var height: Double = 560
}

enum BadgeColorPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case slate
    case pink
    case indigo
    case mint
    case blue
    case cyan
    case orange
    case green
    case red
    case purple

    var id: String { rawValue }

    var title: String {
        switch self {
        case .slate: return "Slate"
        case .pink: return "Pink"
        case .indigo: return "Indigo"
        case .mint: return "Mint"
        case .blue: return "Blue"
        case .cyan: return "Cyan"
        case .orange: return "Orange"
        case .green: return "Green"
        case .red: return "Red"
        case .purple: return "Purple"
        }
    }

    var rgbPair: (top: (Double, Double, Double), bottom: (Double, Double, Double)) {
        switch self {
        case .slate:  return ((0.56, 0.59, 0.64), (0.40, 0.43, 0.48))
        case .pink:   return ((1.00, 0.31, 0.60), (0.89, 0.14, 0.45))
        case .indigo: return ((0.48, 0.42, 1.00), (0.34, 0.27, 0.96))
        case .mint:   return ((0.15, 0.82, 0.70), (0.04, 0.66, 0.56))
        case .blue:   return ((0.17, 0.57, 1.00), (0.00, 0.40, 0.96))
        case .cyan:   return ((0.22, 0.78, 0.96), (0.05, 0.62, 0.88))
        case .orange: return ((1.00, 0.62, 0.10), (0.96, 0.45, 0.00))
        case .green:  return ((0.30, 0.84, 0.39), (0.12, 0.67, 0.22))
        case .red:    return ((1.00, 0.36, 0.32), (0.88, 0.17, 0.14))
        case .purple: return ((0.72, 0.39, 0.96), (0.55, 0.22, 0.84))
        }
    }

    var colors: (top: Color, bottom: Color) {
        let pair = rgbPair
        return (
            Color(red: pair.top.0, green: pair.top.1, blue: pair.top.2),
            Color(red: pair.bottom.0, green: pair.bottom.1, blue: pair.bottom.2)
        )
    }
}

struct BlueprintTab: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var title: String
    var group: Int
    var symbol: String
    var badgePreset: BadgeColorPreset
    var sections: [BlueprintSection]

    var searchableTerms: [String] {
        var terms: [String] = []
        for section in sections {
            if let header = section.title, !header.isEmpty {
                terms.append(header)
            }
            for item in section.items {
                if !item.title.isEmpty {
                    terms.append(item.title)
                }
                if let options = item.options {
                    terms.append(contentsOf: options)
                }
                if let buttonLabel = item.buttonLabel, !buttonLabel.isEmpty {
                    terms.append(buttonLabel)
                }
                if let sheetItems = item.sheetItems {
                    terms.append(contentsOf: sheetItems.map(\.title))
                }
            }
        }
        return terms
    }

    func matchedSubtitle(for query: String) -> String? {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return nil }
        if title.localizedCaseInsensitiveContains(needle) {
            return ""
        }
        return searchableTerms.first { $0.localizedCaseInsensitiveContains(needle) }
    }
}

struct BlueprintSection: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var title: String?
    var footer: String?
    var items: [BlueprintItem]
}

struct BlueprintConfirmation: Codable, Equatable, Sendable {
    var title: String
    var message: String?
    var confirmLabel: String
    var destructive: Bool = true
}

struct BlueprintSheetToggle: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var title: String
    var description: String?
    var defaultBool: Bool = false
    var enabledWhen: String?
    var bindingKey: String?
}

enum BlueprintShortcutScope: String, Codable, CaseIterable, Identifiable, Sendable {
    case global
    case local

    var id: String { rawValue }

    var title: String {
        switch self {
        case .global: return "Global"
        case .local: return "Local"
        }
    }
}

enum BlueprintControlCategory: String, CaseIterable, Identifiable, Sendable {
    case togglesAndPickers = "Toggles & Pickers"
    case liquidGlassSliders = "Liquid Glass Sliders"
    case systemAndLists = "System & Lists"
    case actionsAndAbout = "Actions & Info"

    var id: String { rawValue }
}

enum BlueprintControlType: String, Codable, CaseIterable, Identifiable, Sendable {
    case toggle
    case badgedToggle
    case segmented
    case popup
    case detentSlider
    case stepSlider
    case appearanceCards
    case shortcut
    case storageBar
    case appList
    case updateBanner
    case actionButton
    case linkRow
    case aboutHeader

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .toggle: return "Toggle Switch"
        case .badgedToggle: return "Badged Toggle"
        case .segmented: return "Glass Segmented"
        case .popup: return "Pop-Up Menu"
        case .detentSlider: return "Detent Slider"
        case .stepSlider: return "Step Slider"
        case .appearanceCards: return "Appearance Cards"
        case .shortcut: return "Shortcut Recorder"
        case .storageBar: return "Storage Bar"
        case .appList: return "Application List"
        case .updateBanner: return "Update Banner"
        case .actionButton: return "Action Button"
        case .linkRow: return "External Link"
        case .aboutHeader: return "About Header"
        }
    }

    var paletteSubtitle: String {
        switch self {
        case .toggle: return "Switch row with optional subtitle"
        case .badgedToggle: return "Gradient SF icon + switch"
        case .segmented: return "Liquid Glass magnifying lens"
        case .popup: return "Menu picker + optional sheet"
        case .detentSlider: return "Magnetic center detent slider"
        case .stepSlider: return "Discrete stops + deferred commit"
        case .appearanceCards: return "System / Light / Dark preview"
        case .shortcut: return "AppKit recorder pill + reset"
        case .storageBar: return "Segmented capacity bar"
        case .appList: return "Add/remove macOS apps list"
        case .updateBanner: return "Status card + channel picker"
        case .actionButton: return "Normal or destructive action"
        case .linkRow: return "External URL with arrow icon"
        case .aboutHeader: return "App icon, name, and version"
        }
    }

    var paletteSymbol: String {
        switch self {
        case .toggle: return "switch.2"
        case .badgedToggle: return "bell.badge.fill"
        case .segmented: return "capsule.lefthalf.filled"
        case .popup: return "chevron.up.chevron.down"
        case .detentSlider: return "slider.horizontal.3"
        case .stepSlider: return "slider.horizontal.below.square.filled.and.square"
        case .appearanceCards: return "circle.lefthalf.filled"
        case .shortcut: return "command"
        case .storageBar: return "chart.bar.xaxis"
        case .appList: return "app.dashed"
        case .updateBanner: return "arrow.down.circle.fill"
        case .actionButton: return "hand.tap.fill"
        case .linkRow: return "arrow.up.right.square"
        case .aboutHeader: return "info.circle.fill"
        }
    }

    var category: BlueprintControlCategory {
        switch self {
        case .toggle, .badgedToggle, .segmented, .popup:
            return .togglesAndPickers
        case .detentSlider, .stepSlider, .appearanceCards:
            return .liquidGlassSliders
        case .shortcut, .storageBar, .appList, .updateBanner:
            return .systemAndLists
        case .actionButton, .linkRow, .aboutHeader:
            return .actionsAndAbout
        }
    }

    var isToggleProvider: Bool {
        self == .toggle || self == .badgedToggle
    }

    /// Creates a sensible default item for drag-and-drop insertion.
    func makeDefaultItem(id: String) -> BlueprintItem {
        switch self {
        case .toggle:
            return BlueprintItem(
                id: id,
                type: .toggle,
                title: "Enable Feature",
                defaultBool: true
            )
        case .badgedToggle:
            return BlueprintItem(
                id: id,
                type: .badgedToggle,
                title: "Notifications",
                defaultBool: true,
                symbol: "bell.fill",
                badgePreset: .orange
            )
        case .segmented:
            return BlueprintItem(
                id: id,
                type: .segmented,
                title: "Density",
                options: ["Compact", "Balanced", "Comfortable"],
                defaultOption: "Balanced"
            )
        case .popup:
            return BlueprintItem(
                id: id,
                type: .popup,
                title: "Release Channel",
                options: ["Stable", "Beta"],
                defaultOption: "Stable"
            )
        case .detentSlider:
            return BlueprintItem(
                id: id,
                type: .detentSlider,
                title: "Sound Volume",
                defaultValue: 0.5,
                detent: 0.5
            )
        case .stepSlider:
            return BlueprintItem(
                id: id,
                type: .stepSlider,
                title: "Keep History",
                options: ["1 Day", "1 Week", "1 Month", "3 Months", "Forever"],
                defaultOption: "3 Months",
                confirmOnDecrease: true,
                confirmation: BlueprintConfirmation(
                    title: "Reduce retention period?",
                    message: "Entries older than this period will be removed permanently.",
                    confirmLabel: "Delete and Change",
                    destructive: true
                )
            )
        case .appearanceCards:
            return BlueprintItem(
                id: id,
                type: .appearanceCards,
                title: "Appearance",
                defaultOption: "system"
            )
        case .shortcut:
            return BlueprintItem(
                id: id,
                type: .shortcut,
                title: "Quick Open",
                shortcutScope: .global,
                defaultShortcut: "⌥Space"
            )
        case .storageBar:
            return BlueprintItem(
                id: id,
                type: .storageBar,
                title: "Storage Used",
                primaryCategoryLabel: "Media",
                primaryCategoryMB: 148,
                secondaryCategoryLabel: "Database & Index",
                secondaryCategoryMB: 42,
                itemCount: 1284
            )
        case .appList:
            return BlueprintItem(
                id: id,
                type: .appList,
                title: "Excluded Applications",
                sampleApps: ["com.apple.keychainaccess", "com.apple.Passwords"]
            )
        case .updateBanner:
            return BlueprintItem(
                id: id,
                type: .updateBanner,
                title: "Software Updates",
                options: ["Stable", "Beta"],
                defaultOption: "Stable",
                sheetItems: [
                    BlueprintSheetToggle(
                        id: "\(id)_autoCheck",
                        title: "Automatically check for updates",
                        defaultBool: true
                    ),
                    BlueprintSheetToggle(
                        id: "\(id)_autoDownload",
                        title: "Download new updates when available",
                        description: "Installs on next launch",
                        defaultBool: false,
                        enabledWhen: "\(id)_autoCheck"
                    ),
                ]
            )
        case .actionButton:
            return BlueprintItem(
                id: id,
                type: .actionButton,
                title: "Clear Cache",
                buttonLabel: "Clear…",
                destructive: true,
                confirmation: BlueprintConfirmation(
                    title: "Clear cached data?",
                    message: "This action cannot be undone.",
                    confirmLabel: "Clear Data",
                    destructive: true
                )
            )
        case .linkRow:
            return BlueprintItem(
                id: id,
                type: .linkRow,
                title: "Website",
                buttonLabel: "example.com",
                url: "https://example.com"
            )
        case .aboutHeader:
            return BlueprintItem(
                id: id,
                type: .aboutHeader,
                title: "MyApp",
                versionText: "1.0.0 (1)"
            )
        }
    }
}

struct BlueprintItem: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var type: BlueprintControlType
    var title: String
    var description: String? = nil
    var enabledWhen: String? = nil
    var bindingKey: String? = nil
    var agentNote: String? = nil

    // Toggle / Badged Toggle
    var defaultBool: Bool? = nil
    var symbol: String? = nil
    var badgePreset: BadgeColorPreset? = nil

    // Segmented / Popup / Step Slider / Appearance
    var options: [String]? = nil
    var defaultOption: String? = nil

    // Detent Slider
    var defaultValue: Double? = nil
    var detent: Double? = nil

    // Shortcut
    var shortcutScope: BlueprintShortcutScope? = nil
    var defaultShortcut: String? = nil

    // Action Button / Link / Confirmation
    var buttonLabel: String? = nil
    var destructive: Bool? = nil
    var confirmOnDecrease: Bool? = nil
    var confirmation: BlueprintConfirmation? = nil

    // Update Banner / Popup Options Sheet
    var sheetItems: [BlueprintSheetToggle]? = nil

    // Storage Bar
    var primaryCategoryLabel: String? = nil
    var primaryCategoryMB: Int? = nil
    var secondaryCategoryLabel: String? = nil
    var secondaryCategoryMB: Int? = nil
    var itemCount: Int? = nil

    // App List
    var sampleApps: [String]? = nil

    // Link / About
    var url: String? = nil
    var versionText: String? = nil
}

// MARK: - Validation (Shared by Studio UI & CLI)

struct BlueprintValidationIssue: Identifiable, Equatable, Sendable {
    enum Severity: String, Sendable {
        case error
        case warning
    }

    let id: String
    let severity: Severity
    let message: String
    let tabID: String?
    let itemID: String?
}

extension SettingsBlueprint {
    func validate() -> [BlueprintValidationIssue] {
        var issues: [BlueprintValidationIssue] = []

        if schemaVersion != 1 {
            issues.append(.init(
                id: "schemaVersion",
                severity: .error,
                message: "Unsupported schemaVersion \(schemaVersion); expected 1.",
                tabID: nil,
                itemID: nil
            ))
        }
        if appName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            issues.append(.init(
                id: "appName-empty",
                severity: .error,
                message: "App name cannot be empty.",
                tabID: nil,
                itemID: nil
            ))
        }
        if tabs.isEmpty {
            issues.append(.init(
                id: "tabs-empty",
                severity: .error,
                message: "Blueprint must contain at least one tab.",
                tabID: nil,
                itemID: nil
            ))
        }

        var seenTabIDs = Set<String>()
        var seenItemIDs = Set<String>()

        for tab in tabs {
            if !seenTabIDs.insert(tab.id).inserted {
                issues.append(.init(
                    id: "dup-tab-\(tab.id)",
                    severity: .error,
                    message: "Duplicate tab id '\(tab.id)'.",
                    tabID: tab.id,
                    itemID: nil
                ))
            }

            let tabToggleIDs = Set(
                tab.sections
                    .flatMap(\.items)
                    .filter { $0.type.isToggleProvider }
                    .map(\.id)
            )

            for section in tab.sections {
                for item in section.items {
                    if !seenItemIDs.insert(item.id).inserted {
                        issues.append(.init(
                            id: "dup-item-\(item.id)",
                            severity: .error,
                            message: "Duplicate control id '\(item.id)'.",
                            tabID: tab.id,
                            itemID: item.id
                        ))
                    }

                    if let desc = item.description, desc.count > 95 {
                        issues.append(.init(
                            id: "desc-long-\(item.id)",
                            severity: .warning,
                            message: "'\(item.title)' description exceeds 1-line guidance (\(desc.count) chars).",
                            tabID: tab.id,
                            itemID: item.id
                        ))
                    }

                    if let dep = item.enabledWhen, !dep.isEmpty {
                        if dep == item.id {
                            issues.append(.init(
                                id: "self-dep-\(item.id)",
                                severity: .error,
                                message: "'\(item.title)' cannot depend on itself.",
                                tabID: tab.id,
                                itemID: item.id
                            ))
                        } else if !tabToggleIDs.contains(dep) {
                            issues.append(.init(
                                id: "missing-dep-\(item.id)",
                                severity: .error,
                                message: "'\(item.title)' references unknown toggle '\(dep)' in tab '\(tab.title)'.",
                                tabID: tab.id,
                                itemID: item.id
                            ))
                        }
                    }

                    switch item.type {
                    case .segmented, .stepSlider, .popup:
                        let count = item.options?.count ?? 0
                        if count < 2 {
                            issues.append(.init(
                                id: "options-\(item.id)",
                                severity: .error,
                                message: "'\(item.title)' requires at least 2 options.",
                                tabID: tab.id,
                                itemID: item.id
                            ))
                        }
                        if item.type == .segmented && count > 5 {
                            issues.append(.init(
                                id: "segmented-many-\(item.id)",
                                severity: .warning,
                                message: "'\(item.title)' has \(count) segments; 2–4 fit best in a 780pt settings window.",
                                tabID: tab.id,
                                itemID: item.id
                            ))
                        }
                    default:
                        break
                    }
                }
            }
        }

        return issues
    }

    var totalControlCount: Int {
        tabs.reduce(0) { sum, tab in
            sum + tab.sections.reduce(0) { $0 + $1.items.count }
        }
    }
}
