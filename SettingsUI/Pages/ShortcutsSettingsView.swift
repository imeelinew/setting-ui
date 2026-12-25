import SwiftUI

struct ShortcutsSettingsView: View {
    var body: some View {
        PreferencesForm {
            Section("Global") {
                ShortcutSettingRow(label: "Global Hotkey", shortcut: .showWindow)
            }

            Section("Local") {
                ShortcutSettingRow(label: "Local Binding", shortcut: .quickAction)
            }
        }
    }
}
