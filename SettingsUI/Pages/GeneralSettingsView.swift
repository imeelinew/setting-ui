import AppKit
import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var settings: DemoSettings
    @State private var showUpdateOptionsSheet = false
    @State private var statusNow = Date()

    private static let releaseNotesURL = URL(string: "https://example.com/settings-ui/releases")!

    var body: some View {
        PreferencesForm {
            Section {
                VStack(spacing: 0) {
                    // Row 1: App icon with gradient status badge + status + capsule action button
                    HStack(spacing: 10) {
                        ZStack(alignment: .bottomTrailing) {
                            Image(nsImage: NSApp.applicationIconImage)
                                .resizable()
                                .interpolation(.high)
                                .frame(width: 40, height: 40)

                            updateStatusBadge
                                .frame(width: 17.5, height: 17.5)
                                .shadow(color: .black.opacity(0.26), radius: 2, y: 1)
                                .offset(x: -1.5, y: -3.0)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(updateStatusTitle)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(.primary)
                            updateStatusSubtitle
                        }

                        Spacer(minLength: 10)

                        updateActionControls
                    }
                    .padding(.top, -2)
                    .padding(.bottom, 8)

                    Divider()

                    // Row 2: Menu picker + info button opening modal options sheet
                    HStack(spacing: 8) {
                        Text("Update Channel")
                            .font(.system(size: 13))
                            .foregroundStyle(.primary)

                        Spacer(minLength: 10)

                        Picker("Update Channel", selection: $settings.updateChannel) {
                            ForEach(UpdateChannel.allCases) { channel in
                                Text(channel.title).tag(channel)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .fixedSize()

                        Button {
                            showUpdateOptionsSheet = true
                        } label: {
                            Image(systemName: "info.circle")
                                .font(.system(size: 15, weight: .regular))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Update Options"))
                    }
                    .padding(.top, 8)
                    .padding(.bottom, -2)
                }
            }

            Section("Startup") {
                SettingsToggleRow(
                    title: "Launch at Login",
                    isOn: $settings.launchAtLogin
                )

                SettingsToggleRow(
                    title: "Show Menu Bar Icon",
                    description: "Keep a quick-access icon in the menu bar",
                    isOn: $settings.showMenuBarIcon
                )

                SettingsToggleRow(
                    title: "Animate Icon",
                    isOn: $settings.animateMenuBarIcon
                )
                .disabled(!settings.showMenuBarIcon)
                .opacity(settings.showMenuBarIcon ? 1 : 0.5)
            }

            Section("Window") {
                PreferencesRow(label: "Display Screen") {
                    LiquidGlassSegmentedPicker(
                        options: DisplayScreenOption.allCases,
                        selection: $settings.displayScreen,
                        labelKey: { LocalizedStringKey($0.title) }
                    )
                }
            }
        }
        .onAppear {
            statusNow = Date()
        }
        .onChange(of: settings.lastUpdateCheckDate) {
            statusNow = Date()
        }
        .sheet(isPresented: $showUpdateOptionsSheet) {
            UpdateOptionsSheet(settings: settings)
        }
    }

    @ViewBuilder
    private var updateStatusBadge: some View {
        switch settings.updateStatus {
        case .upToDate:
            statusBadgeCircle(
                colors: [
                    Color(red: 0.56, green: 0.89, blue: 0.30),
                    Color(red: 0.09, green: 0.65, blue: 0.05),
                ],
                symbol: "checkmark.circle",
                symbolSize: 13.5,
                weight: .semibold
            )
        case .checking, .installing:
            statusBadgeCircle(
                colors: [
                    Color(red: 0.35, green: 0.68, blue: 1.0),
                    Color(red: 0.08, green: 0.44, blue: 0.96),
                ],
                symbol: "arrow.trianglehead.2.clockwise",
                symbolSize: 10.5,
                weight: .bold
            )
        case .updateAvailable, .downloading, .extracting:
            statusBadgeCircle(
                colors: [
                    Color(red: 0.35, green: 0.68, blue: 1.0),
                    Color(red: 0.08, green: 0.44, blue: 0.96),
                ],
                symbol: "arrow.down.circle",
                symbolSize: 13.5,
                weight: .semibold
            )
        case .readyToInstall:
            statusBadgeCircle(
                colors: [
                    Color(red: 0.56, green: 0.89, blue: 0.30),
                    Color(red: 0.09, green: 0.65, blue: 0.05),
                ],
                symbol: "arrow.clockwise.circle",
                symbolSize: 13.5,
                weight: .semibold
            )
        case .error:
            statusBadgeCircle(
                colors: [
                    Color(red: 1.0, green: 0.56, blue: 0.24),
                    Color(red: 0.90, green: 0.24, blue: 0.18),
                ],
                symbol: "exclamationmark.circle",
                symbolSize: 13.5,
                weight: .semibold
            )
        }
    }

    private func statusBadgeCircle(
        colors: [Color],
        symbol: String,
        symbolSize: CGFloat,
        weight: Font.Weight
    ) -> some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
            Image(systemName: symbol)
                .font(.system(size: symbolSize, weight: weight))
                .foregroundStyle(.white)
        }
    }

    private var updateStatusTitle: String {
        switch settings.updateStatus {
        case .upToDate:
            return "SettingsUI is up to date"
        case .checking:
            return "Checking for updates…"
        case .updateAvailable(let version):
            return "SettingsUI \(version) is available"
        case .downloading(let version, _, _):
            return "Downloading SettingsUI \(version)…"
        case .extracting:
            return "Preparing update…"
        case .readyToInstall(let version):
            return "SettingsUI \(version) is ready to install"
        case .installing:
            return "Installing update…"
        case .error:
            return "Update check failed"
        }
    }

    @ViewBuilder
    private var updateStatusSubtitle: some View {
        switch settings.updateStatus {
        case .upToDate:
            Text(lastCheckedSubtitle)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        case .checking:
            Text("Checking for a new version")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        case .updateAvailable:
            HStack(spacing: 6) {
                Text("Current version \(settings.currentVersionString)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)

                Text("·")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.tertiary)

                Link(destination: Self.releaseNotesURL) {
                    HStack(spacing: 2) {
                        Text("Release Notes")
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9.5, weight: .medium))
                    }
                    .font(.system(size: 11.5))
                }
            }
        case .downloading(_, let received, let expected):
            VStack(alignment: .leading, spacing: 3) {
                if expected > 0 {
                    ProgressView(value: Double(received), total: Double(expected))
                        .progressViewStyle(.linear)
                        .controlSize(.small)
                        .frame(maxWidth: 200)
                    Text("\(Self.formatBytes(received)) / \(Self.formatBytes(expected))")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                } else {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .controlSize(.small)
                        .frame(maxWidth: 200)
                }
            }
        case .extracting(_, let progress):
            ProgressView(value: progress, total: 1)
                .progressViewStyle(.linear)
                .controlSize(.small)
                .frame(maxWidth: 200)
        case .readyToInstall:
            Text("Relaunch to finish updating")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        case .installing:
            Text("Relaunching shortly")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        case .error(let message):
            Text(message)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
    }

    @ViewBuilder
    private var updateActionControls: some View {
        switch settings.updateStatus {
        case .upToDate:
            Button("Check Now") {
                settings.checkForUpdates()
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.regular)
        case .checking, .downloading:
            Button("Cancel") {
                settings.cancelUpdateOperation()
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.regular)
        case .updateAvailable:
            Button("Update Now") {
                settings.installAvailableUpdate()
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.regular)
        case .extracting, .installing:
            EmptyView()
        case .readyToInstall:
            HStack(spacing: 6) {
                Button("Later") {
                    settings.dismissAvailableUpdate()
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.regular)

                Button("Relaunch Now") {
                    settings.installAvailableUpdate()
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.regular)
            }
        case .error:
            Button("Try Again") {
                settings.checkForUpdates()
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.regular)
        }
    }

    private static func formatBytes(_ bytes: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(min(bytes, UInt64(Int64.max))), countStyle: .file)
    }

    private var lastCheckedSubtitle: String {
        guard let date = settings.lastUpdateCheckDate else {
            return "Never checked"
        }
        let elapsed = max(0, statusNow.timeIntervalSince(date))
        if elapsed < 60 {
            return "Last checked just now"
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return "Last checked \(formatter.localizedString(for: date, relativeTo: statusNow))"
    }
}

private struct UpdateOptionsSheet: View {
    @Bindable var settings: DemoSettings
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack(alignment: .center, spacing: 14) {
                    SettingsRowTitle(title: "Automatically check for updates")
                    Spacer(minLength: 12)
                    Toggle(
                        "Automatically check for updates",
                        isOn: $settings.automaticallyChecksForUpdates
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)

                Rectangle()
                    .fill(Color.primary.opacity(0.08))
                    .frame(height: 0.5)
                    .padding(.horizontal, 14)

                HStack(alignment: .center, spacing: 14) {
                    SettingsRowTitle(
                        title: "Download new updates when available",
                        description: "Installs on next launch"
                    )
                    Spacer(minLength: 12)
                    Toggle(
                        "Download new updates when available",
                        isOn: $settings.automaticallyDownloadsUpdates
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(!settings.automaticallyChecksForUpdates)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .opacity(settings.automaticallyChecksForUpdates ? 1 : 0.5)
            }
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.055) : Color.black.opacity(0.032))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.055),
                        lineWidth: 0.5
                    )
            )
            .padding(18)

            Divider()

            HStack {
                Spacer()
                Button("Done") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .frame(width: 436)
    }
}
