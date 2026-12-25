import SwiftUI

struct ShortcutsSettingsView: View {
    var body: some View {
        PreferencesForm {
            Section("Global") {
                ShortcutSettingRow(label: "Show Window", shortcut: .showWindow)
            }

            Section("Local") {
                ShortcutSettingRow(label: "Quick Action", shortcut: .quickAction)
            }
        }
    }
}
