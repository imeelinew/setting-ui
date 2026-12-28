import SwiftUI

struct StudioWindowView: View {
    @Bindable var store: StudioStore
    let onOpenShowcase: () -> Void

    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        VStack(spacing: 0) {
            studioToolbar
            Divider()

            HSplitView {
                if store.mode == .design {
                    StudioPaletteView(store: store)
                        .frame(minWidth: 230, idealWidth: 252, maxWidth: 290)
                }

                canvasStage
                    .frame(minWidth: 780, maxWidth: .infinity, maxHeight: .infinity)

                if store.mode == .design {
                    StudioInspectorView(store: store)
                        .frame(minWidth: 264, idealWidth: 288, maxWidth: 340)
                }
            }
        }
        .sheet(isPresented: $store.showingHandoffSheet) {
            StudioHandoffSheet(store: store)
        }
    }

    // MARK: - Top Studio Toolbar

    private var studioToolbar: some View {
        HStack(spacing: 10) {
            // Left: Templates + File Actions
            Menu {
                ForEach(BlueprintPreset.allCases) { preset in
                    Button {
                        store.applyPreset(preset)
                    } label: {
                        Text(preset.rawValue)
                    }
                }
                Divider()
                Button("Open Reference Showcase Window") {
                    onOpenShowcase()
                }
            } label: {
                Label("Templates", systemImage: "square.grid.2x2")
                    .font(.system(size: 12, weight: .medium))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Divider().frame(height: 16)

            Button {
                store.openBlueprintPanel()
            } label: {
                Image(systemName: "folder")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("Open Blueprint JSON (⌘O)")

            Button {
                _ = store.saveBlueprint(forcePanel: false)
            } label: {
                Image(systemName: "square.and.arrow.down")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("Save Blueprint JSON (⌘S)")

            HStack(spacing: 2) {
                Button {
                    store.undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!store.canUndo)
                .help("Undo (⌘Z)")

                Button {
                    store.redo()
                } label: {
                    Image(systemName: "arrow.uturn.forward")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!store.canRedo)
                .help("Redo (⇧⌘Z)")
            }

            Spacer()

            // Center: Real Liquid Glass Mode Switcher (Design vs Live Preview)
            LiquidGlassSegmentedPicker(
                options: StudioMode.allCases,
                selection: $store.mode,
                labelKey: { LocalizedStringKey($0.rawValue) }
            )

            Spacer()

            // Right: Canvas Appearance + Validation Pill + Agent Handoff CTA
            Button {
                switch store.previewSchemeOverride {
                case nil: store.previewSchemeOverride = (systemScheme == .dark ? .light : .dark)
                case .light: store.previewSchemeOverride = .dark
                case .dark: store.previewSchemeOverride = nil
                @unknown default: store.previewSchemeOverride = nil
                }
            } label: {
                Image(systemName: appearanceToggleSymbol)
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("Toggle Canvas Appearance (System / Light / Dark)")

            validationStatusButton

            if store.isAgentSession {
                Button("Cancel") {
                    store.completeAgentSession(applied: false)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.regular)

                Button {
                    store.completeAgentSession(applied: true)
                } label: {
                    Label("Send to Agent", systemImage: "sparkles")
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.regular)
            } else {
                Button {
                    store.showingHandoffSheet = true
                } label: {
                    Label("Hand Off to Agent", systemImage: "sparkles")
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.regular)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 48)
        .background(.bar)
    }

    private var appearanceToggleSymbol: String {
        switch store.previewSchemeOverride {
        case nil: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        @unknown default: return "circle.lefthalf.filled"
        }
    }

    private var validationStatusButton: some View {
        let errors = store.errorCount
        let warnings = store.warningCount
        let tint: Color = errors > 0 ? .red : (warnings > 0 ? .orange : .green)
        let icon = errors > 0 ? "xmark.circle.fill" : (warnings > 0 ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
        let text = errors > 0 ? "\(errors) Error\(errors == 1 ? "" : "s")" : (warnings > 0 ? "\(warnings) Warning\(warnings == 1 ? "" : "s")" : "Valid")

        return Button {
            store.showingValidationPopover.toggle()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                Text(text)
                    .font(.system(size: 11.5, weight: .medium))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(tint.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .popover(isPresented: $store.showingValidationPopover, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Schema Validation")
                    .font(.system(size: 12.5, weight: .semibold))
                if store.validationIssues.isEmpty {
                    Text("All \(store.blueprint.tabs.count) tabs and \(store.blueprint.totalControlCount) controls pass SettingsUI rules.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.validationIssues) { issue in
                        Button {
                            store.focusIssue(issue)
                            store.showingValidationPopover = false
                        } label: {
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: issue.severity == .error ? "xmark.circle.fill" : "exclamationmark.triangle.fill")
                                    .foregroundStyle(issue.severity == .error ? .red : .orange)
                                    .font(.system(size: 11.5))
                                Text(issue.message)
                                    .font(.system(size: 11.5))
                                    .multilineTextAlignment(.leading)
                                    .foregroundStyle(.primary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(14)
            .frame(width: 300)
        }
    }

    // MARK: - Center Canvas Stage

    private var canvasStage: some View {
        ZStack(alignment: .bottom) {
            // Subtle neutral studio backdrop
            CanvasBackdrop()

            ScrollView([.horizontal, .vertical], showsIndicators: false) {
                VStack(spacing: 12) {
                    if store.isAgentSession {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .foregroundStyle(Color.accentColor)
                            Text("AI Agent Session — drag & customize your settings, then click Send to Agent")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.regularMaterial, in: Capsule())
                    }

                    BlueprintCanvasView(store: store)
                }
                .padding(28)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Ephemeral status toast
            if let status = store.statusBanner {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(status)
                        .font(.system(size: 12, weight: .medium))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.14), radius: 8, y: 4)
                .padding(.bottom, 16)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.18), value: store.statusBanner)
    }
}

private struct CanvasBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        ZStack {
            (dark ? Color(white: 0.095) : Color(white: 0.915))
            RadialGradient(
                colors: [
                    Color.accentColor.opacity(dark ? 0.08 : 0.05),
                    .clear,
                ],
                center: .top,
                startRadius: 20,
                endRadius: 520
            )
        }
        .ignoresSafeArea()
    }
}
