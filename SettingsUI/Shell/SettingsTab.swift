import SwiftUI

enum SettingsTab: Int, CaseIterable, Hashable, Identifiable {
    case general, appearance, shortcuts, storage, privacy, about

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .appearance: return "Appearance"
        case .shortcuts: return "Shortcuts"
        case .storage: return "Storage"
        case .privacy: return "Privacy"
        case .about: return "About"
        }
    }

    var symbolName: String {
        switch self {
        case .general: return "gearshape.fill"
        case .appearance: return "paintpalette.fill"
        case .shortcuts: return "command"
        case .storage: return "internaldrive.fill"
        case .privacy: return "hand.raised.fill"
        case .about: return "info.circle.fill"
        }
    }

    /// Top-to-bottom vertical gradient fills for the 22x22 sidebar icon badges.
    var badgeColors: (top: Color, bottom: Color) {
        switch self {
        case .general:
            return (Color(red: 0.56, green: 0.59, blue: 0.64), Color(red: 0.40, green: 0.43, blue: 0.48))
        case .appearance:
            return (Color(red: 1.00, green: 0.31, blue: 0.60), Color(red: 0.89, green: 0.14, blue: 0.45))
        case .shortcuts:
            return (Color(red: 0.48, green: 0.42, blue: 1.00), Color(red: 0.34, green: 0.27, blue: 0.96))
        case .storage:
            return (Color(red: 0.15, green: 0.82, blue: 0.70), Color(red: 0.04, green: 0.66, blue: 0.56))
        case .privacy:
            return (Color(red: 0.17, green: 0.57, blue: 1.00), Color(red: 0.00, green: 0.40, blue: 0.96))
        case .about:
            return (Color(red: 0.22, green: 0.78, blue: 0.96), Color(red: 0.05, green: 0.62, blue: 0.88))
        }
    }

    /// Sidebar section breaks: (General, Appearance), (Shortcuts), (Storage, Privacy), (About).
    var sidebarGroup: Int {
        switch self {
        case .general, .appearance: return 0
        case .shortcuts: return 1
        case .storage, .privacy: return 2
        case .about: return 3
        }
    }

    /// Setting labels indexed by the sidebar search field.
    var searchableTerms: [String] {
        switch self {
        case .general:
            return [
                "Updates", "Pop-Up Button", "Check Now",
                "Automatically check for updates", "Download new updates when available",
                "Toggles", "Switch", "Described Switch", "Dependent Switch",
                "Segmented Control", "Liquid Glass Lens", "Compact", "Balanced", "Comfortable",
            ]
        case .appearance:
            return [
                "Color Scheme", "Follow System", "Light", "Dark",
                "Detent Slider", "Enabled", "Magnetic Detent",
                "Badged Row", "Gradient Badge",
            ]
        case .shortcuts:
            return [
                "Global", "Global Hotkey",
                "Local", "Local Binding",
            ]
        case .storage:
            return [
                "Capacity Bar", "Storage Used",
                "Step Slider", "Deferred Commit",
                "Destructive Action", "State Machine", "Clear",
            ]
        case .privacy:
            return [
                "Application List", "Add Application",
            ]
        case .about:
            return [
                "Version", "Links", "External Link",
            ]
        }
    }

    /// Returns an empty string when the tab title matches, a matched setting term for subtitle
    /// display, or `nil` when nothing in this tab matches `query`.
    func matchedSubtitle(for query: String) -> String? {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return nil }
        if title.localizedCaseInsensitiveContains(needle) {
            return ""
        }
        return searchableTerms.first { $0.localizedCaseInsensitiveContains(needle) }
    }
}
