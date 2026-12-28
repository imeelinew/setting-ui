import SwiftUI

struct StudioHandoffSheet: View {
    @Bindable var store: StudioStore
    @Environment(\.dismiss) private var dismiss

    @State private var copiedState: String? = nil

    private var jsonText: String {
        (try? store.blueprint.encodedJSONString()) ?? "{}"
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.accentColor, Color.accentColor.opacity(0.72)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    Image(systemName: "sparkles")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 36, height: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Hand Off Blueprint to AI Agent")
                        .font(.system(size: 15, weight: .semibold))
                    Text("\(store.blueprint.tabs.count) tabs · \(store.blueprint.totalControlCount) controls · Schema v\(store.blueprint.schemaVersion)")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if let copiedState {
                    Text(copiedState)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.green.opacity(0.12)))
                }
            }
            .padding(18)

            Divider()

            // Primary Action Cards
            HStack(spacing: 12) {
                handoffActionButton(
                    title: "Copy Agent Prompt",
                    subtitle: "Ready to paste into Claude / Codex / Cursor",
                    icon: "doc.on.doc.fill",
                    prominent: true
                ) {
                    store.copyAgentPrompt()
                    flash("Copied Prompt")
                }

                handoffActionButton(
                    title: "Save Blueprint JSON",
                    subtitle: store.fileURL?.lastPathComponent ?? "Save as settings-ui.json",
                    icon: "square.and.arrow.down.fill",
                    prominent: false
                ) {
                    if store.saveBlueprint(forcePanel: store.fileURL == nil) != nil {
                        flash("Saved JSON")
                    }
                }

                handoffActionButton(
                    title: "Copy Raw JSON",
                    subtitle: "Blueprint IR only",
                    icon: "curlybraces",
                    prominent: false
                ) {
                    store.copyBlueprintJSON()
                    flash("Copied JSON")
                }
            }
            .padding(16)

            // CLI Hint Strip
            if let path = store.fileURL?.path {
                HStack(spacing: 8) {
                    Image(systemName: "terminal")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    Text("Scaffold SwiftUI: ./tools/settings-studio scaffold \"\(path)\" --out ./Sources/Settings --include-kit")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }

            // JSON Preview
            ScrollView {
                Text(jsonText)
                    .font(.system(size: 11.5, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(NSColor.textBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.75)
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 16)

            Divider()

            HStack {
                if store.errorCount > 0 {
                    Label("\(store.errorCount) validation error(s) found", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.red)
                } else {
                    Label("Blueprint passes all SettingsUI schema checks", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.green)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .frame(width: 680, height: 540)
    }

    private func handoffActionButton(
        title: String,
        subtitle: String,
        icon: String,
        prominent: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(prominent ? Color.white : Color.accentColor)
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(prominent ? Color.white : Color.primary)
                Text(subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(prominent ? Color.white.opacity(0.85) : Color.secondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(prominent ? Color.accentColor : Color.primary.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(prominent ? Color.clear : Color.primary.opacity(0.09), lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
    }

    private func flash(_ label: String) {
        copiedState = label
        Task {
            try? await Task.sleep(for: .seconds(2))
            if copiedState == label { copiedState = nil }
        }
    }
}
