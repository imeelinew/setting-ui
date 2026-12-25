import SwiftUI

struct AppearanceSettingsView: View {
    @Bindable var settings: DemoSettings

    var body: some View {
        PreferencesForm {
            Section("Color Scheme") {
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

            Section("Detent Slider") {
                SettingsToggleRow(
                    title: "Enabled",
                    isOn: $settings.sliderEnabled
                )

                PreferencesRow(label: "Magnetic Detent") {
                    MagneticDetentSlider(value: $settings.detentValue)
                }
                .disabled(!settings.sliderEnabled)
            }

            Section("Badged Row") {
                Toggle(isOn: $settings.badgedToggle) {
                    HStack(spacing: 10) {
                        SettingsBadgeIcon(
                            symbolName: "bell.fill",
                            topColor: Color(red: 1.00, green: 0.62, blue: 0.10),
                            bottomColor: Color(red: 0.96, green: 0.45, blue: 0.00)
                        )
                        SettingsRowTitle(title: "Gradient Badge")
                    }
                }
                .toggleStyle(.switch)
            }
        }
    }
}
