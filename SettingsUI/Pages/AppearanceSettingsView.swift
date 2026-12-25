import SwiftUI

struct AppearanceSettingsView: View {
    @Bindable var settings: DemoSettings

    var body: some View {
        PreferencesForm {
            Section("Appearance") {
                HStack(spacing: 16) {
                    ForEach(AppAppearance.allCases) { option in
                        AppearanceSchemeCard(
                            appearance: option,
                            isSelected: settings.appearance == option
                        ) {
                            settings.appearance = option
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Sound") {
                SettingsToggleRow(
                    title: "Sound Effects",
                    isOn: $settings.soundEffectsEnabled
                )

                PreferencesRow(label: "Volume") {
                    MagneticDetentSlider(value: $settings.soundVolume)
                }
                .disabled(!settings.soundEffectsEnabled)
            }

            Section("Categories") {
                Toggle(isOn: $settings.notificationsEnabled) {
                    HStack(spacing: 10) {
                        SettingsBadgeIcon(
                            symbolName: "bell.fill",
                            topColor: Color(red: 1.00, green: 0.62, blue: 0.10),
                            bottomColor: Color(red: 0.96, green: 0.45, blue: 0.00)
                        )
                        SettingsRowTitle(title: "Notifications")
                    }
                }
                .toggleStyle(.switch)
            }
        }
    }
}
