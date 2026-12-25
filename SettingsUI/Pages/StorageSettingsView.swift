import SwiftUI

struct StorageSettingsView: View {
    @Bindable var settings: DemoSettings

    @State private var pendingRetention: RetentionPeriod?
    @State private var confirmingRetentionChange = false
    @State private var confirmingClearData = false

    var body: some View {
        PreferencesForm {
            Section("Capacity Bar") {
                StorageBreakdownView(breakdown: settings.storage)
            }

            Section("Step Slider") {
                PreferencesRow(label: "Deferred Commit") {
                    // Hold the pending choice while the confirmation sheet is open;
                    // cancelling lets the glass knob spring back to the active value.
                    GlassStepSlider(
                        options: RetentionPeriod.allCases,
                        selection: pendingRetention ?? settings.retention,
                        title: { LocalizedStringKey($0.title) },
                        onCommit: { requestRetentionChange(to: $0) }
                    )
                    .accessibilityLabel(Text("Deferred Commit"))
                }
            }

            Section("Destructive Action") {
                PreferencesRow(label: "State Machine") {
                    switch settings.dataState {
                    case .populated:
                        Button("Clear…") {
                            confirmingClearData = true
                        }
                        .foregroundStyle(.red)
                    case .empty:
                        Button("Restore…") {
                            settings.restoreSampleData()
                        }
                    case .restoring:
                        Button("Restoring…") {}
                            .disabled(true)
                    }
                }
            }
        }
        .confirmationDialog(
            "Reduce retention to \(pendingRetention?.title ?? "")?",
            isPresented: $confirmingRetentionChange,
            titleVisibility: .visible,
            presenting: pendingRetention
        ) { target in
            Button("Delete and Change", role: .destructive) {
                settings.retention = target
                pendingRetention = nil
            }
            Button("Cancel", role: .cancel) {
                pendingRetention = nil
            }
        } message: { _ in
            Text("Entries older than this period will be removed permanently.")
        }
        .confirmationDialog(
            "Clear local data?",
            isPresented: $confirmingClearData,
            titleVisibility: .visible
        ) {
            Button("Clear Data", role: .destructive) {
                settings.clearStorageData()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This action cannot be undone.")
        }
    }

    private func requestRetentionChange(to target: RetentionPeriod) {
        guard target != settings.retention else { return }
        if target.rank < settings.retention.rank {
            pendingRetention = target
            confirmingRetentionChange = true
        } else {
            settings.retention = target
        }
    }
}
