import SwiftUI

struct StudioInspectorView: View {
    @Bindable var store: StudioStore

    private static let curatedSymbols: [String] = [
        "gearshape.fill", "paintpalette.fill", "command", "internaldrive.fill",
        "hand.raised.fill", "info.circle.fill", "bell.fill", "sparkles",
        "icloud.fill", "network", "lock.fill", "person.crop.circle.fill",
        "keyboard.fill", "speaker.wave.2.fill", "display", "puzzlepiece.extension.fill",
        "bolt.fill", "tray.full.fill", "folder.fill", "terminal.fill",
        "wand.and.stars", "globe", "slider.horizontal.3", "checkmark.shield.fill",
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(inspectorHeaderTitle)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if store.selection != .app {
                    Button {
                        store.selection = .app
                    } label: {
                        Text("App")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 38)

            Divider()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    switch store.selection {
                    case .app:
                        appInspector
                    case .tab(let tabID):
                        if let tab = store.blueprint.tabs.first(where: { $0.id == tabID }) {
                            tabInspector(tab)
                        } else {
                            appInspector
                        }
                    case .section(let tabID, let secID):
                        if let tab = store.blueprint.tabs.first(where: { $0.id == tabID }),
                           let sec = tab.sections.first(where: { $0.id == secID })
                        {
                            sectionInspector(sec, in: tab)
                        } else {
                            appInspector
                        }
                    case .item(let tabID, let secID, let itemID):
                        if let tab = store.blueprint.tabs.first(where: { $0.id == tabID }),
                           let sec = tab.sections.first(where: { $0.id == secID }),
                           let item = sec.items.first(where: { $0.id == itemID })
                        {
                            itemInspector(item, in: sec, tab: tab)
                        } else {
                            appInspector
                        }
                    }
                }
                .padding(14)
            }
        }
        .background(Color(NSColor.controlBackgroundColor).opacity(0.5))
    }

    private var inspectorHeaderTitle: String {
        switch store.selection {
        case .app: return "App & Window"
        case .tab: return "Tab Inspector"
        case .section: return "Section Inspector"
        case .item: return "Control Inspector"
        }
    }

    // MARK: - App Inspector

    private var appInspector: some View {
        VStack(alignment: .leading, spacing: 14) {
            InspectorGroup("Application") {
                InspectorTextField(
                    label: "App Name",
                    text: Binding(
                        get: { store.blueprint.appName },
                        set: { value in store.mutate { $0.appName = value } }
                    )
                )

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Width (720–960)")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        TextField(
                            "780",
                            value: Binding(
                                get: { Int(store.blueprint.window.width) },
                                set: { v in store.mutate { $0.window.width = Double(min(max(v, 720), 960)) } }
                            ),
                            format: .number
                        )
                        .textFieldStyle(.roundedBorder)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Height (480–760)")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        TextField(
                            "560",
                            value: Binding(
                                get: { Int(store.blueprint.window.height) },
                                set: { v in store.mutate { $0.window.height = Double(min(max(v, 480), 760)) } }
                            ),
                            format: .number
                        )
                        .textFieldStyle(.roundedBorder)
                    }
                }
            }

            InspectorGroup("AI Agent Context", icon: "sparkles") {
                Text("Global architecture notes passed directly to your coding agent.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                TextEditor(
                    text: Binding(
                        get: { store.blueprint.agentContext ?? "" },
                        set: { value in
                            store.mutate { $0.agentContext = value.isEmpty ? nil : value }
                        }
                    )
                )
                .font(.system(size: 12))
                .frame(height: 84)
                .padding(4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color(NSColor.textBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75)
                )
            }

            InspectorGroup("Summary") {
                HStack {
                    Text("Tabs")
                    Spacer()
                    Text("\(store.blueprint.tabs.count)").monospacedDigit().foregroundStyle(.secondary)
                }
                .font(.system(size: 12))
                HStack {
                    Text("Controls")
                    Spacer()
                    Text("\(store.blueprint.totalControlCount)").monospacedDigit().foregroundStyle(.secondary)
                }
                .font(.system(size: 12))
            }
        }
    }

    // MARK: - Tab Inspector

    private func tabInspector(_ tab: BlueprintTab) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            InspectorGroup("Tab Identity") {
                InspectorTextField(
                    label: "Title",
                    text: tabBinding(tab.id, get: \.title, set: { $0.title = $1 })
                )
                InspectorTextField(
                    label: "Identifier (Slug)",
                    text: tabBinding(tab.id, get: \.id, set: { target, newID in
                        let cleaned = newID.filter { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
                        guard !cleaned.isEmpty else { return }
                        if target.id == store.selectedTabID { store.selectedTabID = cleaned }
                        target.id = cleaned
                    }),
                    monospaced: true
                )

                Stepper(
                    value: tabBinding(tab.id, get: \.group, set: { $0.group = $1 }),
                    in: 0...9
                ) {
                    HStack {
                        Text("Sidebar Group")
                            .font(.system(size: 12))
                        Spacer()
                        Text("Group \(tab.group + 1)")
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }

            InspectorGroup("Badge Gradient") {
                badgePresetGrid(
                    selected: tab.badgePreset,
                    onSelect: { preset in
                        mutateTab(tab.id) { $0.badgePreset = preset }
                    }
                )
            }

            InspectorGroup("SF Symbol") {
                InspectorTextField(
                    label: "Symbol Name",
                    text: tabBinding(tab.id, get: \.symbol, set: { $0.symbol = $1 }),
                    monospaced: true
                )
                symbolPickerGrid(selected: tab.symbol) { sym in
                    mutateTab(tab.id) { $0.symbol = sym }
                }
            }

            HStack(spacing: 8) {
                Button("Duplicate") { store.duplicateTab(tab.id) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                Spacer()
                Button("Delete Tab", role: .destructive) { store.deleteTab(tab.id) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(store.blueprint.tabs.count <= 1)
            }
        }
    }

    // MARK: - Section Inspector

    private func sectionInspector(_ section: BlueprintSection, in tab: BlueprintTab) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            InspectorGroup("Section") {
                InspectorTextField(
                    label: "Header Title",
                    placeholder: "Optional section header",
                    text: sectionBinding(tab.id, section.id, get: { $0.title ?? "" }, set: {
                        $0.title = $1.isEmpty ? nil : $1
                    })
                )
                InspectorTextField(
                    label: "Footer Note",
                    placeholder: "Optional footer caption",
                    text: sectionBinding(tab.id, section.id, get: { $0.footer ?? "" }, set: {
                        $0.footer = $1.isEmpty ? nil : $1
                    })
                )
            }

            HStack(spacing: 8) {
                Button {
                    store.moveSection(section.id, in: tab.id, offset: -1)
                } label: {
                    Label("Up", systemImage: "arrow.up")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    store.moveSection(section.id, in: tab.id, offset: 1)
                } label: {
                    Label("Down", systemImage: "arrow.down")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()

                Button("Delete", role: .destructive) {
                    store.deleteSection(section.id, in: tab.id)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }

    // MARK: - Item Inspector

    private func itemInspector(
        _ item: BlueprintItem,
        in section: BlueprintSection,
        tab: BlueprintTab
    ) -> some View {
        let toggleProviders = tab.sections
            .flatMap(\.items)
            .filter { $0.type.isToggleProvider && $0.id != item.id }

        return VStack(alignment: .leading, spacing: 14) {
            // Control Header Badge
            HStack(spacing: 8) {
                Image(systemName: item.type.paletteSymbol)
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.type.displayName)
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(item.type.rawValue)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                HStack(spacing: 4) {
                    Button {
                        store.moveItem(item.id, in: tab.id, sectionID: section.id, offset: -1)
                    } label: {
                        Image(systemName: "arrow.up")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)

                    Button {
                        store.moveItem(item.id, in: tab.id, sectionID: section.id, offset: 1)
                    } label: {
                        Image(systemName: "arrow.down")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.accentColor.opacity(0.08))
            )

            // Basic Content
            InspectorGroup("Content") {
                InspectorTextField(
                    label: "Title",
                    text: itemBinding(tab.id, section.id, item.id, get: \.title, set: { $0.title = $1 })
                )

                if item.type != .aboutHeader && item.type != .appearanceCards && item.type != .updateBanner && item.type != .storageBar && item.type != .appList {
                    InspectorTextField(
                        label: "Description (1 line max)",
                        placeholder: "Omit if label is self-explanatory",
                        text: itemBinding(tab.id, section.id, item.id, get: { $0.description ?? "" }, set: {
                            $0.description = $1.isEmpty ? nil : $1
                        })
                    )
                }

                InspectorTextField(
                    label: "Control ID",
                    text: itemBinding(tab.id, section.id, item.id, get: \.id, set: { target, newID in
                        let cleaned = newID.filter { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
                        guard !cleaned.isEmpty else { return }
                        target.id = cleaned
                    }),
                    monospaced: true
                )
            }

            // Type-specific Controls
            typeSpecificInspector(item, in: section, tab: tab)

            // Conditional Dependency
            if !toggleProviders.isEmpty && item.type != .aboutHeader {
                InspectorGroup("Dependency") {
                    Picker(
                        "Enabled When",
                        selection: itemBinding(
                            tab.id, section.id, item.id,
                            get: { $0.enabledWhen ?? "" },
                            set: { $0.enabledWhen = $1.isEmpty ? nil : $1 }
                        )
                    ) {
                        Text("Always Enabled").tag("")
                        ForEach(toggleProviders) { provider in
                            Text("\(provider.title) (\(provider.id))").tag(provider.id)
                        }
                    }
                    .font(.system(size: 12))
                }
            }

            // AI Agent Handoff Metadata
            InspectorGroup("AI Agent Handoff", icon: "sparkles") {
                InspectorTextField(
                    label: "State Binding Key",
                    placeholder: "e.g. settings.launchAtLogin",
                    text: itemBinding(tab.id, section.id, item.id, get: { $0.bindingKey ?? "" }, set: {
                        $0.bindingKey = $1.isEmpty ? nil : $1
                    }),
                    monospaced: true
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text("Agent Instruction")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    TextEditor(
                        text: itemBinding(tab.id, section.id, item.id, get: { $0.agentNote ?? "" }, set: {
                            $0.agentNote = $1.isEmpty ? nil : $1
                        })
                    )
                    .font(.system(size: 11.5))
                    .frame(height: 64)
                    .padding(4)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color(NSColor.textBackgroundColor))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75)
                    )
                }
            }

            // Row Actions
            HStack {
                Button("Duplicate") {
                    store.duplicateItem(item.id, in: tab.id, sectionID: section.id)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()

                Button("Delete", role: .destructive) {
                    store.deleteItem(item.id, in: tab.id, sectionID: section.id)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }

    @ViewBuilder
    private func typeSpecificInspector(
        _ item: BlueprintItem,
        in section: BlueprintSection,
        tab: BlueprintTab
    ) -> some View {
        switch item.type {
        case .toggle:
            InspectorGroup("Switch") {
                Toggle(
                    "Default On",
                    isOn: itemBinding(tab.id, section.id, item.id, get: { $0.defaultBool ?? false }, set: {
                        $0.defaultBool = $1
                    })
                )
                .font(.system(size: 12))
            }

        case .badgedToggle:
            InspectorGroup("Badged Switch") {
                Toggle(
                    "Default On",
                    isOn: itemBinding(tab.id, section.id, item.id, get: { $0.defaultBool ?? true }, set: {
                        $0.defaultBool = $1
                    })
                )
                .font(.system(size: 12))

                badgePresetGrid(selected: item.badgePreset ?? .orange) { preset in
                    mutateItem(tab.id, section.id, item.id) { $0.badgePreset = preset }
                }

                InspectorTextField(
                    label: "SF Symbol",
                    text: itemBinding(tab.id, section.id, item.id, get: { $0.symbol ?? "bell.fill" }, set: {
                        $0.symbol = $1
                    }),
                    monospaced: true
                )
            }

        case .segmented, .popup, .stepSlider:
            InspectorGroup("Options") {
                optionsListEditor(item: item, sectionID: section.id, tabID: tab.id)

                if item.type == .stepSlider {
                    Toggle(
                        "Confirm when decreasing",
                        isOn: itemBinding(tab.id, section.id, item.id, get: { $0.confirmOnDecrease ?? false }, set: {
                            $0.confirmOnDecrease = $1
                            if $1 && $0.confirmation == nil {
                                $0.confirmation = BlueprintConfirmation(
                                    title: "Reduce \(item.title)?",
                                    message: "Older items may be removed permanently.",
                                    confirmLabel: "Continue",
                                    destructive: true
                                )
                            }
                        })
                    )
                    .font(.system(size: 12))

                    if item.confirmOnDecrease == true {
                        confirmationEditor(item: item, sectionID: section.id, tabID: tab.id)
                    }
                }
            }

        case .detentSlider:
            InspectorGroup("Magnetic Detent") {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Default Value")
                        Spacer()
                        Text("\(Int(((item.defaultValue ?? 0.5) * 100).rounded()))%")
                            .monospacedDigit().foregroundStyle(.secondary)
                    }
                    .font(.system(size: 11.5))
                    Slider(
                        value: itemBinding(tab.id, section.id, item.id, get: { $0.defaultValue ?? 0.5 }, set: {
                            $0.defaultValue = $1
                        }),
                        in: 0...1
                    )
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Detent Stop")
                        Spacer()
                        Text("\(Int(((item.detent ?? 0.5) * 100).rounded()))%")
                            .monospacedDigit().foregroundStyle(.secondary)
                    }
                    .font(.system(size: 11.5))
                    Slider(
                        value: itemBinding(tab.id, section.id, item.id, get: { $0.detent ?? 0.5 }, set: {
                            $0.detent = $1
                        }),
                        in: 0...1
                    )
                }
            }

        case .shortcut:
            InspectorGroup("Keyboard Shortcut") {
                Picker(
                    "Scope",
                    selection: itemBinding(tab.id, section.id, item.id, get: { $0.shortcutScope ?? .global }, set: {
                        $0.shortcutScope = $1
                    })
                ) {
                    ForEach(BlueprintShortcutScope.allCases) { scope in
                        Text(scope.title).tag(scope)
                    }
                }
                .pickerStyle(.segmented)

                InspectorTextField(
                    label: "Default Shortcut",
                    placeholder: "e.g. ⌥Space, ⌘K",
                    text: itemBinding(tab.id, section.id, item.id, get: { $0.defaultShortcut ?? "" }, set: {
                        $0.defaultShortcut = $1
                    })
                )
            }

        case .actionButton:
            InspectorGroup("Action Button") {
                InspectorTextField(
                    label: "Button Label",
                    text: itemBinding(tab.id, section.id, item.id, get: { $0.buttonLabel ?? "Run…" }, set: {
                        $0.buttonLabel = $1
                    })
                )

                Toggle(
                    "Destructive (Red)",
                    isOn: itemBinding(tab.id, section.id, item.id, get: { $0.destructive ?? false }, set: {
                        $0.destructive = $1
                    })
                )
                .font(.system(size: 12))

                Toggle(
                    "Confirmation Dialog",
                    isOn: itemBinding(tab.id, section.id, item.id, get: { $0.confirmation != nil }, set: { target, enabled in
                        if enabled {
                            target.confirmation = target.confirmation ?? BlueprintConfirmation(
                                title: "Confirm \(item.title)?",
                                message: "This action cannot be undone.",
                                confirmLabel: item.buttonLabel ?? "Confirm",
                                destructive: item.destructive ?? true
                            )
                        } else {
                            target.confirmation = nil
                        }
                    })
                )
                .font(.system(size: 12))

                if item.confirmation != nil {
                    confirmationEditor(item: item, sectionID: section.id, tabID: tab.id)
                }
            }

        case .storageBar:
            InspectorGroup("Storage Categories") {
                InspectorTextField(
                    label: "Primary Category",
                    text: itemBinding(tab.id, section.id, item.id, get: { $0.primaryCategoryLabel ?? "Media" }, set: {
                        $0.primaryCategoryLabel = $1
                    })
                )
                InspectorTextField(
                    label: "Secondary Category",
                    text: itemBinding(tab.id, section.id, item.id, get: { $0.secondaryCategoryLabel ?? "Database & Index" }, set: {
                        $0.secondaryCategoryLabel = $1
                    })
                )
            }

        case .linkRow:
            InspectorGroup("External Link") {
                InspectorTextField(
                    label: "Link Text",
                    text: itemBinding(tab.id, section.id, item.id, get: { $0.buttonLabel ?? "" }, set: {
                        $0.buttonLabel = $1
                    })
                )
                InspectorTextField(
                    label: "URL",
                    text: itemBinding(tab.id, section.id, item.id, get: { $0.url ?? "" }, set: {
                        $0.url = $1
                    }),
                    monospaced: true
                )
            }

        case .aboutHeader:
            InspectorGroup("Version") {
                InspectorTextField(
                    label: "Version Display",
                    text: itemBinding(tab.id, section.id, item.id, get: { $0.versionText ?? "1.0.0 (1)" }, set: {
                        $0.versionText = $1
                    })
                )
            }

        case .updateBanner:
            InspectorGroup("Channels") {
                optionsListEditor(item: item, sectionID: section.id, tabID: tab.id)
            }

        case .appearanceCards, .appList:
            EmptyView()
        }
    }

    // MARK: - Sub-Editors

    private func optionsListEditor(item: BlueprintItem, sectionID: String, tabID: String) -> some View {
        let options = item.options ?? []
        return VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(options.enumerated()), id: \.offset) { idx, opt in
                HStack(spacing: 6) {
                    TextField(
                        "Option",
                        text: Binding(
                            get: { opt },
                            set: { newVal in
                                mutateItem(tabID, sectionID, item.id) { target in
                                    var list = target.options ?? []
                                    guard idx < list.count else { return }
                                    let oldVal = list[idx]
                                    list[idx] = newVal
                                    target.options = list
                                    if target.defaultOption == oldVal {
                                        target.defaultOption = newVal
                                    }
                                }
                            }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))

                    Button {
                        mutateItem(tabID, sectionID, item.id) { target in
                            var list = target.options ?? []
                            guard list.count > 2, idx < list.count else { return }
                            list.remove(at: idx)
                            target.options = list
                        }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .disabled(options.count <= 2)
                }
            }

            HStack {
                Button {
                    mutateItem(tabID, sectionID, item.id) { target in
                        var list = target.options ?? []
                        list.append("Option \(list.count + 1)")
                        target.options = list
                    }
                } label: {
                    Label("Add Option", systemImage: "plus")
                        .font(.system(size: 11.5))
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)

                Spacer()
            }

            if !options.isEmpty {
                Picker(
                    "Default",
                    selection: itemBinding(tabID, sectionID, item.id, get: { $0.defaultOption ?? options.first ?? "" }, set: {
                        $0.defaultOption = $1
                    })
                ) {
                    ForEach(options, id: \.self) { opt in
                        Text(opt).tag(opt)
                    }
                }
                .font(.system(size: 12))
            }
        }
    }

    private func confirmationEditor(item: BlueprintItem, sectionID: String, tabID: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            InspectorTextField(
                label: "Dialog Title",
                text: itemBinding(tabID, sectionID, item.id, get: { $0.confirmation?.title ?? "" }, set: {
                    $0.confirmation?.title = $1
                })
            )
            InspectorTextField(
                label: "Dialog Message",
                text: itemBinding(tabID, sectionID, item.id, get: { $0.confirmation?.message ?? "" }, set: {
                    $0.confirmation?.message = $1.isEmpty ? nil : $1
                })
            )
            InspectorTextField(
                label: "Confirm Button",
                text: itemBinding(tabID, sectionID, item.id, get: { $0.confirmation?.confirmLabel ?? "Confirm" }, set: {
                    $0.confirmation?.confirmLabel = $1
                })
            )
        }
    }

    private func badgePresetGrid(
        selected: BadgeColorPreset,
        onSelect: @escaping (BadgeColorPreset) -> Void
    ) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
            ForEach(BadgeColorPreset.allCases) { preset in
                Button {
                    onSelect(preset)
                } label: {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [preset.colors.top, preset.colors.bottom],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(height: 24)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(
                                    selected == preset ? Color.primary : Color.clear,
                                    lineWidth: 2
                                )
                        )
                }
                .buttonStyle(.plain)
                .help(preset.title)
            }
        }
    }

    private func symbolPickerGrid(
        selected: String,
        onSelect: @escaping (String) -> Void
    ) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 6) {
            ForEach(Self.curatedSymbols, id: \.self) { sym in
                Button {
                    onSelect(sym)
                } label: {
                    Image(systemName: sym)
                        .font(.system(size: 12.5))
                        .frame(maxWidth: .infinity)
                        .frame(height: 26)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(selected == sym ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.05))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(selected == sym ? Color.accentColor : Color.clear, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .help(sym)
            }
        }
    }

    // MARK: - Binding Helpers

    private func mutateTab(_ tabID: String, _ block: (inout BlueprintTab) -> Void) {
        store.mutate { bp in
            guard let idx = bp.tabs.firstIndex(where: { $0.id == tabID }) else { return }
            block(&bp.tabs[idx])
        }
    }

    private func tabBinding<T>(
        _ tabID: String,
        get: @escaping (BlueprintTab) -> T,
        set: @escaping (inout BlueprintTab, T) -> Void
    ) -> Binding<T> {
        Binding(
            get: {
                guard let tab = store.blueprint.tabs.first(where: { $0.id == tabID }) else {
                    return get(store.blueprint.tabs[0])
                }
                return get(tab)
            },
            set: { newValue in
                mutateTab(tabID) { set(&$0, newValue) }
            }
        )
    }

    private func sectionBinding<T>(
        _ tabID: String,
        _ sectionID: String,
        get: @escaping (BlueprintSection) -> T,
        set: @escaping (inout BlueprintSection, T) -> Void
    ) -> Binding<T> {
        Binding(
            get: {
                guard let tab = store.blueprint.tabs.first(where: { $0.id == tabID }),
                      let sec = tab.sections.first(where: { $0.id == sectionID })
                else {
                    return get(BlueprintSection(id: "", title: nil, footer: nil, items: []))
                }
                return get(sec)
            },
            set: { newValue in
                store.mutate { bp in
                    guard let tIdx = bp.tabs.firstIndex(where: { $0.id == tabID }),
                          let sIdx = bp.tabs[tIdx].sections.firstIndex(where: { $0.id == sectionID })
                    else { return }
                    set(&bp.tabs[tIdx].sections[sIdx], newValue)
                }
            }
        )
    }

    private func mutateItem(
        _ tabID: String,
        _ sectionID: String,
        _ itemID: String,
        _ block: (inout BlueprintItem) -> Void
    ) {
        store.mutate { bp in
            guard let tIdx = bp.tabs.firstIndex(where: { $0.id == tabID }),
                  let sIdx = bp.tabs[tIdx].sections.firstIndex(where: { $0.id == sectionID }),
                  let iIdx = bp.tabs[tIdx].sections[sIdx].items.firstIndex(where: { $0.id == itemID })
            else { return }
            block(&bp.tabs[tIdx].sections[sIdx].items[iIdx])
        }
    }

    private func itemBinding<T>(
        _ tabID: String,
        _ sectionID: String,
        _ itemID: String,
        get: @escaping (BlueprintItem) -> T,
        set: @escaping (inout BlueprintItem, T) -> Void
    ) -> Binding<T> {
        Binding(
            get: {
                guard let tab = store.blueprint.tabs.first(where: { $0.id == tabID }),
                      let sec = tab.sections.first(where: { $0.id == sectionID }),
                      let item = sec.items.first(where: { $0.id == itemID })
                else {
                    return get(BlueprintItem(id: "", type: .toggle, title: ""))
                }
                return get(item)
            },
            set: { newValue in
                mutateItem(tabID, sectionID, itemID) { set(&$0, newValue) }
            }
        )
    }
}

private struct InspectorGroup<Content: View>: View {
    let title: String
    var icon: String? = nil
    @ViewBuilder var content: Content

    init(_ title: String, icon: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }
                Text(title.uppercased())
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                content
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.primary.opacity(0.035))
            )
        }
    }
}

private struct InspectorTextField: View {
    let label: String
    var placeholder: String = ""
    @Binding var text: String
    var monospaced: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            TextField(placeholder, text: $text)
                .textFieldStyle(.roundedBorder)
                .font(monospaced ? .system(size: 11.5, design: .monospaced) : .system(size: 12))
        }
    }
}
