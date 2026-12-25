import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PrivacySettingsView: View {
    @Bindable var settings: DemoSettings

    var body: some View {
        PreferencesForm {
            Section {
                if settings.ignoredApps.isEmpty {
                    Text("No applications")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(settings.ignoredApps, id: \.self) { bundleID in
                        DisabledAppRow(bundleID: bundleID) {
                            settings.ignoredApps.removeAll { $0 == bundleID }
                        }
                    }
                }

                Button(action: addExcludedApp) {
                    Label("Add Application…", systemImage: "plus")
                }
                .buttonStyle(.borderless)
            } header: {
                Text("Application List")
            } footer: {
                Text("Selected applications are excluded automatically.")
            }
        }
    }

    private func addExcludedApp() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.application]
        panel.treatsFilePackagesAsDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.prompt = "Add"
        guard panel.runModal() == .OK else { return }

        var apps = settings.ignoredApps
        for url in panel.urls {
            guard let bundleID = Bundle(url: url)?.bundleIdentifier,
                !apps.contains(bundleID)
            else { continue }
            apps.append(bundleID)
        }
        settings.ignoredApps = apps
    }
}

private struct DisabledAppRow: View {
    let bundleID: String
    let onRemove: () -> Void

    private var appURL: URL? {
        AppIconCache.applicationURL(forBundleIdentifier: bundleID)
    }

    private var displayName: String {
        guard let url = appURL else { return bundleID }
        if let bundle = Bundle(url: url) {
            let localized = bundle.localizedInfoDictionary
            let info = bundle.infoDictionary
            if let name = localized?["CFBundleDisplayName"] as? String
                ?? info?["CFBundleDisplayName"] as? String
            {
                return name
            }
            if let name = localized?["CFBundleName"] as? String
                ?? info?["CFBundleName"] as? String
            {
                return name
            }
        }
        return FileManager.default.displayName(atPath: url.path)
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: appURL.map { AppIconCache.icon(forFile: $0.path) } ?? genericIcon)
                .resizable()
                .frame(width: 22, height: 22)
            Text(displayName)
                .font(.body)
                .lineLimit(1)
            Spacer(minLength: 12)
            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
        }
    }

    private var genericIcon: NSImage {
        NSWorkspace.shared.icon(for: .applicationBundle)
    }
}
