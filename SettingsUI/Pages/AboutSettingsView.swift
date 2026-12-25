import AppKit
import SwiftUI

struct AboutSettingsView: View {
    private static let repositoryURL = URL(string: "https://example.com/settings-ui")!

    private var appName: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "SettingsUI"
    }

    private var versionString: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        PreferencesForm {
            Section {
                HStack(alignment: .center, spacing: 14) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 56, height: 56)

                    VStack(alignment: .leading, spacing: 2.5) {
                        Text(appName)
                            .font(.title2.weight(.semibold))
                        Text("Version \(versionString)")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 0)
                }
            }

            Section("Links") {
                HStack {
                    Text("External Link")
                    Spacer()
                    Link(destination: Self.repositoryURL) {
                        HStack(spacing: 4) {
                            Text("example.com/settings-ui")
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 11, weight: .medium))
                        }
                    }
                }
            }
        }
    }
}
