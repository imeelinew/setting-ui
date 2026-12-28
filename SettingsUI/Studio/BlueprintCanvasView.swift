import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Live authentic macOS 27 (Tahoe) Settings window rendered directly from a `SettingsBlueprint`.
/// In `Design` mode it supports click-to-select and drag-and-drop; in `Preview` mode it is 100% live & interactive.
struct BlueprintCanvasView: View {
    @Bindable var store: StudioStore

    @State private var dropTargetedTabID: String?
    @State private var dropTargetedSectionID: String?
    @State private var dropTargetedItemID: String?
    @State private var activeOptionsSheetItem: BlueprintItem?
    @State private var activeConfirmationItem: BlueprintItem?
    @State private var pendingStepSelection: (itemID: String, target: String)?

    @Environment(\.colorScheme) private var systemScheme

    private var effectiveScheme: ColorScheme {
        store.previewSchemeOverride ?? systemScheme
    }

    var body: some View {
        let width = CGFloat(min(max(store.blueprint.window.width, 720), 960))
        let height = CGFloat(min(max(store.blueprint.window.height, 480), 760))

        VStack(spacing: 0) {
            windowChromeFrame(width: width, height: height)
        }
        .sheet(item: $activeOptionsSheetItem) { item in
            BlueprintOptionsSheet(item: item, runtime: store.runtime)
        }
        .confirmationDialog(
            activeConfirmationItem?.confirmation?.title ?? "Confirm action?",
            isPresented: Binding(
                get: { activeConfirmationItem != nil },
                set: { if !$0 { activeConfirmationItem = nil; pendingStepSelection = nil } }
            ),
            titleVisibility: .visible,
            presenting: activeConfirmationItem
        ) { item in
            let confirm = item.confirmation
            Button(
                confirm?.confirmLabel ?? "Confirm",
                role: (confirm?.destructive ?? true) ? .destructive : nil
            ) {
                if let pending = pendingStepSelection, pending.itemID == item.id {
                    store.runtime.optionValues[item.id] = pending.target
                    pendingStepSelection = nil
                } else if item.type == .actionButton {
                    if let storageItem = store.activeTab?.sections.flatMap(\.items).first(where: { $0.type == .storageBar }) {
                        store.runtime.clearedStorageIDs.insert(storageItem.id)
                    }
                    store.showBanner("Executed '\(item.title)' in preview")
                }
                activeConfirmationItem = nil
            }
            Button("Cancel", role: .cancel) {
                pendingStepSelection = nil
                activeConfirmationItem = nil
            }
        } message: { item in
            if let message = item.confirmation?.message, !message.isEmpty {
                Text(message)
            }
        }
    }

    private func windowChromeFrame(width: CGFloat, height: CGFloat) -> some View {
        let dark = effectiveScheme == .dark
        let windowBg = dark ? Color(white: 0.14) : Color(NSColor.windowBackgroundColor)
        let sidebarBg = dark ? Color(white: 0.175) : Color(white: 0.945)

        return HStack(spacing: 0) {
            // MARK: Sidebar Column
            VStack(spacing: 0) {
                // Authentic macOS traffic lights header
                HStack(spacing: 8) {
                    Circle().fill(Color(red: 1.0, green: 0.37, blue: 0.34)).frame(width: 12, height: 12)
                    Circle().fill(Color(red: 1.0, green: 0.74, blue: 0.18)).frame(width: 12, height: 12)
                    Circle().fill(Color(red: 0.16, green: 0.79, blue: 0.25)).frame(width: 12, height: 12)
                    Spacer()
                    if store.mode == .design {
                        Button {
                            store.selection = .app
                        } label: {
                            Image(systemName: "macwindow")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(store.selection == .app ? Color.accentColor : .secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Select App & Window Settings")
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 38)

                sidebarContent
            }
            .frame(width: 218)
            .background(sidebarBg)

            Divider()

            // MARK: Detail Column
            VStack(spacing: 0) {
                detailToolbarHeader
                Divider().opacity(0.45)
                detailPageBody
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(windowBg)
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    store.selection == .app && store.mode == .design
                        ? Color.accentColor.opacity(0.8)
                        : Color.primary.opacity(dark ? 0.16 : 0.12),
                    lineWidth: store.selection == .app && store.mode == .design ? 2 : 0.75
                )
        )
        .shadow(color: .black.opacity(dark ? 0.45 : 0.18), radius: 22, y: 10)
        .environment(\.colorScheme, effectiveScheme)
    }

    // MARK: - Sidebar

    private var sidebarContent: some View {
        let query = store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let matchedTabs: [(tab: BlueprintTab, subtitle: String?)] = store.blueprint.tabs.compactMap { tab in
            if query.isEmpty { return (tab, nil) }
            guard let subtitle = tab.matchedSubtitle(for: query) else { return nil }
            return (tab, subtitle.isEmpty ? nil : subtitle)
        }
        let groupedTabs: [[(tab: BlueprintTab, subtitle: String?)]] = Dictionary(
            grouping: matchedTabs,
            by: { $0.tab.group }
        )
        .sorted { $0.key < $1.key }
        .map(\.value)

        return VStack(spacing: 0) {
            // 28pt capsule search bar matching SettingsWindowController
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                TextField("Search Settings", text: $store.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                if !store.searchQuery.isEmpty {
                    Button {
                        store.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.primary.opacity(0.065))
            )
            .padding(.horizontal, 12)
            .padding(.top, 2)
            .padding(.bottom, 12)

            if matchedTabs.isEmpty {
                VStack {
                    Text("No matching settings")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(groupedTabs.enumerated()), id: \.offset) { groupIndex, entries in
                            if groupIndex > 0 {
                                Spacer().frame(height: 12)
                            }
                            ForEach(entries, id: \.tab.id) { entry in
                                sidebarRow(tab: entry.tab, subtitle: entry.subtitle)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 10)
                }
            }

            if store.mode == .design {
                Divider().opacity(0.5)
                Button {
                    store.addTab()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 12.5))
                        Text("Add Tab")
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func sidebarRow(tab: BlueprintTab, subtitle: String?) -> some View {
        let isActive = store.selectedTabID == tab.id
        let isDirectlySelected = store.mode == .design && store.selection == .tab(tab.id)
        let isDropTarget = dropTargetedTabID == tab.id

        let rowView = Button {
            store.selectTab(tab.id, recordHistory: true, updateSelection: store.mode == .design)
        } label: {
            HStack(spacing: 9) {
                SettingsBadgeIcon(
                    symbolName: tab.symbol,
                    topColor: tab.badgePreset.colors.top,
                    bottomColor: tab.badgePreset.colors.bottom,
                    symbolSize: 11.5
                )

                VStack(alignment: .leading, spacing: 1) {
                    Text(tab.title)
                        .font(.system(size: 13, weight: isActive ? .medium : .regular))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, subtitle == nil ? 5 : 4)
            .frame(minHeight: 32)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isActive ? Color.primary.opacity(0.085) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(
                        isDirectlySelected ? Color.accentColor : Color.clear,
                        lineWidth: 1.5
                    )
            )
            .overlay(alignment: .top) {
                if isDropTarget {
                    Capsule()
                        .fill(Color.accentColor)
                        .frame(height: 2.5)
                        .padding(.horizontal, 4)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)

        if store.mode == .design {
            rowView
                .draggable(StudioDragPayload.tab(tab.id).rawValue)
                .dropDestination(for: String.self) { items, _ in
                    guard let first = items.first,
                          let payload = StudioDragPayload(rawValue: first),
                          case .tab(let sourceID) = payload
                    else { return false }
                    store.moveTab(sourceID, before: tab.id)
                    return true
                } isTargeted: { targeted in
                    dropTargetedTabID = targeted ? tab.id : (dropTargetedTabID == tab.id ? nil : dropTargetedTabID)
                }
                .contextMenu {
                    Button("Duplicate Tab") { store.duplicateTab(tab.id) }
                    Button("Add Section") { store.addSection(in: tab.id) }
                    Divider()
                    Button("Delete Tab", role: .destructive) { store.deleteTab(tab.id) }
                        .disabled(store.blueprint.tabs.count <= 1)
                }
        } else {
            rowView
        }
    }

    // MARK: - Detail Toolbar Header

    private var detailToolbarHeader: some View {
        HStack(spacing: 10) {
            HStack(spacing: 2) {
                Button {
                    store.goBack()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 24, height: 22)
                }
                .buttonStyle(.plain)
                .foregroundStyle(store.canGoBack ? .primary : .quaternary)
                .disabled(!store.canGoBack)

                Button {
                    store.goForward()
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 24, height: 22)
                }
                .buttonStyle(.plain)
                .foregroundStyle(store.canGoForward ? .primary : .quaternary)
                .disabled(!store.canGoForward)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.primary.opacity(0.06))
            )

            Text(store.activeTab?.title ?? store.blueprint.appName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)

            Spacer()

            if store.mode == .design, let tab = store.activeTab {
                Button {
                    store.addSection(in: tab.id)
                } label: {
                    Label("Section", systemImage: "plus")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
    }

    // MARK: - Detail Page

    @ViewBuilder
    private var detailPageBody: some View {
        if let tab = store.activeTab {
            PreferencesForm {
                if tab.sections.isEmpty {
                    emptyTabDropZone(tab: tab)
                } else {
                    ForEach(tab.sections) { section in
                        renderedSection(section, in: tab)
                    }
                }

                if store.mode == .design {
                    Section {
                        Button {
                            store.addSection(in: tab.id)
                        } label: {
                            HStack {
                                Spacer()
                                Label("Add Section", systemImage: "plus.rectangle.on.rectangle")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.secondary)
                                Spacer()
                            }
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        } else {
            Text("No tab selected")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func emptyTabDropZone(tab: BlueprintTab) -> some View {
        Section {
            VStack(spacing: 8) {
                Image(systemName: "square.dashed.inset.filled")
                    .font(.system(size: 24))
                    .foregroundStyle(.tertiary)
                Text("Drop a control here or click + Add Section")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
            .dropDestination(for: String.self) { items, _ in
                guard let raw = items.first,
                      let payload = StudioDragPayload(rawValue: raw),
                      case .palette(let type) = payload
                else { return false }
                store.insertNewItem(type: type, in: tab.id)
                return true
            }
        }
    }

    @ViewBuilder
    private func renderedSection(_ section: BlueprintSection, in tab: BlueprintTab) -> some View {
        let isSectionSelected = store.mode == .design
            && store.selection == .section(tabID: tab.id, sectionID: section.id)
        let isSectionDropTarget = dropTargetedSectionID == section.id

        Section {
            if section.items.isEmpty {
                emptySectionDropZone(section: section, tab: tab)
            } else {
                ForEach(section.items) { item in
                    renderedRowWrapper(item: item, section: section, tab: tab)
                }
            }

            if store.mode == .design && !section.items.isEmpty {
                sectionTailDropZone(section: section, tab: tab)
            }
        } header: {
            if store.mode == .design {
                HStack(spacing: 8) {
                    Text(section.title?.isEmpty == false ? section.title! : "Untitled Section")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isSectionSelected ? Color.accentColor : .secondary)

                    Spacer()

                    HStack(spacing: 6) {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                        Button {
                            store.deleteSection(section.id, in: tab.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                        .help("Delete Section")
                    }
                }
                .padding(.vertical, 2)
                .contentShape(Rectangle())
                .onTapGesture {
                    store.selection = .section(tabID: tab.id, sectionID: section.id)
                }
                .draggable(StudioDragPayload.section(section.id).rawValue)
                .dropDestination(for: String.self) { items, _ in
                    guard let first = items.first else { return false }
                    return store.handleDrop(payloadString: first, tabID: tab.id, sectionID: section.id)
                } isTargeted: { targeted in
                    dropTargetedSectionID = targeted ? section.id : (dropTargetedSectionID == section.id ? nil : dropTargetedSectionID)
                }
                .overlay(alignment: .bottom) {
                    if isSectionDropTarget {
                        Capsule().fill(Color.accentColor).frame(height: 2)
                    }
                }
            } else if let title = section.title, !title.isEmpty {
                Text(title)
            }
        } footer: {
            if let footer = section.footer, !footer.isEmpty {
                Text(footer)
            }
        }
    }

    private func emptySectionDropZone(section: BlueprintSection, tab: BlueprintTab) -> some View {
        let isTargeted = dropTargetedSectionID == section.id
        return HStack {
            Spacer()
            Text(store.mode == .design ? "Drop any control from the left palette here" : "Empty section")
                .font(.system(size: 12))
                .foregroundStyle(isTargeted ? Color.accentColor : .secondary)
            Spacer()
        }
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(
                    isTargeted ? Color.accentColor : Color.primary.opacity(0.12),
                    style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                )
        )
        .contentShape(Rectangle())
        .onTapGesture {
            if store.mode == .design {
                store.selection = .section(tabID: tab.id, sectionID: section.id)
            }
        }
        .dropDestination(for: String.self) { items, _ in
            guard let first = items.first else { return false }
            return store.handleDrop(payloadString: first, tabID: tab.id, sectionID: section.id)
        } isTargeted: { targeted in
            dropTargetedSectionID = targeted ? section.id : (dropTargetedSectionID == section.id ? nil : dropTargetedSectionID)
        }
    }

    private func sectionTailDropZone(section: BlueprintSection, tab: BlueprintTab) -> some View {
        let tailKey = "\(section.id)-tail"
        let isTargeted = dropTargetedItemID == tailKey
        return Rectangle()
            .fill(isTargeted ? Color.accentColor : Color.clear)
            .frame(height: isTargeted ? 3 : 6)
            .listRowInsets(EdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12))
            .dropDestination(for: String.self) { items, _ in
                guard let first = items.first else { return false }
                return store.handleDrop(payloadString: first, tabID: tab.id, sectionID: section.id, beforeItemID: nil)
            } isTargeted: { targeted in
                dropTargetedItemID = targeted ? tailKey : (dropTargetedItemID == tailKey ? nil : dropTargetedItemID)
            }
    }

    // MARK: - Control Row Wrapper (Design Overlay vs Live Preview)

    @ViewBuilder
    private func renderedRowWrapper(
        item: BlueprintItem,
        section: BlueprintSection,
        tab: BlueprintTab
    ) -> some View {
        let isEnabled = store.mode == .design ? true : store.runtime.isEnabled(item, in: tab)
        let isSelected = store.mode == .design
            && store.selection == .item(tabID: tab.id, sectionID: section.id, itemID: item.id)
        let isDropBefore = dropTargetedItemID == item.id

        let controlContent = renderedControl(item: item, tab: tab)
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.5)

        if store.mode == .design {
            ZStack(alignment: .topTrailing) {
                controlContent
                    .allowsHitTesting(false)
                    .padding(.vertical, 2)

                if (item.bindingKey?.isEmpty == false) || (item.agentNote?.isEmpty == false) {
                    HStack(spacing: 3) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 8.5, weight: .semibold))
                        if let key = item.bindingKey, !key.isEmpty {
                            Text(key)
                                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                .lineLimit(1)
                        }
                    }
                    .foregroundStyle(Color.accentColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.accentColor.opacity(0.12))
                    )
                    .offset(y: -4)
                    .allowsHitTesting(false)
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.08) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.5)
            )
            .overlay(alignment: .top) {
                if isDropBefore {
                    Capsule()
                        .fill(Color.accentColor)
                        .frame(height: 2.5)
                        .offset(y: -3)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                store.selection = .item(tabID: tab.id, sectionID: section.id, itemID: item.id)
            }
            .draggable(StudioDragPayload.item(item.id).rawValue)
            .dropDestination(for: String.self) { items, _ in
                guard let first = items.first else { return false }
                return store.handleDrop(
                    payloadString: first,
                    tabID: tab.id,
                    sectionID: section.id,
                    beforeItemID: item.id
                )
            } isTargeted: { targeted in
                dropTargetedItemID = targeted ? item.id : (dropTargetedItemID == item.id ? nil : dropTargetedItemID)
            }
            .contextMenu {
                Button("Move Up") {
                    store.moveItem(item.id, in: tab.id, sectionID: section.id, offset: -1)
                }
                Button("Move Down") {
                    store.moveItem(item.id, in: tab.id, sectionID: section.id, offset: 1)
                }
                Button("Duplicate") {
                    store.duplicateItem(item.id, in: tab.id, sectionID: section.id)
                }
                Divider()
                Button("Delete", role: .destructive) {
                    store.deleteItem(item.id, in: tab.id, sectionID: section.id)
                }
            }
        } else {
            controlContent
        }
    }

    // MARK: - Real SettingsUI Control Rendering

    @ViewBuilder
    private func renderedControl(item: BlueprintItem, tab: BlueprintTab) -> some View {
        switch item.type {
        case .toggle:
            SettingsToggleRow(
                title: LocalizedStringKey(item.title),
                description: item.description.flatMap { $0.isEmpty ? nil : LocalizedStringKey($0) },
                isOn: boolBinding(for: item)
            )

        case .badgedToggle:
            let preset = item.badgePreset ?? .orange
            Toggle(isOn: boolBinding(for: item)) {
                HStack(spacing: 10) {
                    SettingsBadgeIcon(
                        symbolName: item.symbol ?? "bell.fill",
                        topColor: preset.colors.top,
                        bottomColor: preset.colors.bottom
                    )
                    SettingsRowTitle(
                        title: LocalizedStringKey(item.title),
                        description: item.description.flatMap { $0.isEmpty ? nil : LocalizedStringKey($0) }
                    )
                }
            }
            .toggleStyle(.switch)

        case .segmented:
            let opts = normalizedOptions(for: item, fallback: ["Compact", "Balanced", "Comfortable"])
            PreferencesRow(
                label: LocalizedStringKey(item.title),
                description: item.description.flatMap { $0.isEmpty ? nil : LocalizedStringKey($0) }
            ) {
                LiquidGlassSegmentedPicker(
                    options: opts,
                    selection: segmentedBinding(for: item, options: opts),
                    labelKey: { LocalizedStringKey($0.label) }
                )
            }

        case .popup:
            let opts = (item.options?.isEmpty == false) ? item.options! : ["Option A", "Option B"]
            PreferencesRow(
                label: LocalizedStringKey(item.title),
                description: item.description.flatMap { $0.isEmpty ? nil : LocalizedStringKey($0) }
            ) {
                HStack(spacing: 8) {
                    Picker(item.title, selection: optionBinding(for: item, fallback: opts.first ?? "")) {
                        ForEach(opts, id: \.self) { opt in
                            Text(opt).tag(opt)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()

                    if let sheetItems = item.sheetItems, !sheetItems.isEmpty {
                        Button {
                            activeOptionsSheetItem = item
                        } label: {
                            Image(systemName: "info.circle")
                                .font(.system(size: 15, weight: .regular))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

        case .detentSlider:
            PreferencesRow(
                label: LocalizedStringKey(item.title),
                description: item.description.flatMap { $0.isEmpty ? nil : LocalizedStringKey($0) }
            ) {
                MagneticDetentSlider(
                    value: doubleBinding(for: item),
                    detent: item.detent ?? 0.5
                )
            }

        case .stepSlider:
            let opts = (item.options?.isEmpty == false) ? item.options! : ["Low", "Medium", "High"]
            let current = store.runtime.optionValue(for: item)
            let shown = (pendingStepSelection?.itemID == item.id ? pendingStepSelection?.target : nil)
                ?? (opts.contains(current) ? current : opts[0])
            PreferencesRow(
                label: LocalizedStringKey(item.title),
                description: item.description.flatMap { $0.isEmpty ? nil : LocalizedStringKey($0) }
            ) {
                GlassStepSlider(
                    options: opts,
                    selection: shown,
                    title: { LocalizedStringKey($0) },
                    onCommit: { target in
                        let currentIdx = opts.firstIndex(of: current) ?? 0
                        let targetIdx = opts.firstIndex(of: target) ?? 0
                        if item.confirmOnDecrease == true, item.confirmation != nil, targetIdx < currentIdx {
                            pendingStepSelection = (item.id, target)
                            activeConfirmationItem = item
                        } else {
                            store.runtime.optionValues[item.id] = target
                        }
                    }
                )
            }

        case .appearanceCards:
            let currentRaw = store.runtime.optionValue(for: item)
            let current = AppAppearance(rawValue: currentRaw) ?? .system
            HStack(spacing: 16) {
                ForEach(AppAppearance.allCases) { option in
                    AppearanceSchemeCard(
                        appearance: option,
                        isSelected: current == option
                    ) {
                        store.runtime.optionValues[item.id] = option.rawValue
                        switch option {
                        case .system: store.previewSchemeOverride = nil
                        case .light: store.previewSchemeOverride = .light
                        case .dark: store.previewSchemeOverride = .dark
                        }
                    }
                }
            }
            .padding(.vertical, 4)

        case .shortcut:
            BlueprintShortcutPreviewRow(
                title: item.title,
                description: item.description,
                defaultShortcut: item.defaultShortcut ?? "⌥Space",
                currentShortcut: Binding(
                    get: { store.runtime.shortcutStrings[item.id] ?? item.defaultShortcut ?? "" },
                    set: { store.runtime.shortcutStrings[item.id] = $0 }
                )
            )

        case .storageBar:
            let isCleared = store.runtime.clearedStorageIDs.contains(item.id)
            let mediaBytes = isCleared ? 0 : Int64(item.primaryCategoryMB ?? 148) * 1024 * 1024
            let dbBytes = isCleared ? 0 : Int64(item.secondaryCategoryMB ?? 42) * 1024 * 1024
            let count = isCleared ? 0 : (item.itemCount ?? 1284)
            BlueprintStorageBarView(
                title: item.title,
                primaryLabel: item.primaryCategoryLabel ?? "Media",
                primaryBytes: mediaBytes,
                secondaryLabel: item.secondaryCategoryLabel ?? "Database & Index",
                secondaryBytes: dbBytes,
                itemCount: count
            )

        case .appList:
            BlueprintAppListView(
                apps: Binding(
                    get: { store.runtime.appLists[item.id] ?? item.sampleApps ?? [] },
                    set: { store.runtime.appLists[item.id] = $0 }
                )
            )

        case .updateBanner:
            BlueprintUpdateBannerView(
                appName: store.blueprint.appName,
                item: item,
                channel: optionBinding(for: item, fallback: item.options?.first ?? "Stable"),
                isChecking: store.runtime.checkingUpdateIDs.contains(item.id),
                onCheckNow: {
                    store.runtime.checkingUpdateIDs.insert(item.id)
                    Task {
                        try? await Task.sleep(for: .milliseconds(800))
                        store.runtime.checkingUpdateIDs.remove(item.id)
                    }
                },
                onOpenSheet: {
                    activeOptionsSheetItem = item
                }
            )

        case .actionButton:
            PreferencesRow(
                label: LocalizedStringKey(item.title),
                description: item.description.flatMap { $0.isEmpty ? nil : LocalizedStringKey($0) }
            ) {
                Button(item.buttonLabel ?? "Run…") {
                    if item.confirmation != nil {
                        activeConfirmationItem = item
                    } else {
                        store.showBanner("Triggered '\(item.title)'")
                    }
                }
                .foregroundStyle((item.destructive ?? false) ? Color.red : Color.primary)
            }

        case .linkRow:
            HStack {
                SettingsRowTitle(
                    title: LocalizedStringKey(item.title),
                    description: item.description.flatMap { $0.isEmpty ? nil : LocalizedStringKey($0) }
                )
                Spacer()
                if let urlString = item.url, let url = URL(string: urlString) {
                    Link(destination: url) {
                        HStack(spacing: 4) {
                            Text(item.buttonLabel ?? urlString)
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 11, weight: .medium))
                        }
                    }
                } else {
                    Text(item.buttonLabel ?? "Link")
                        .foregroundStyle(.secondary)
                }
            }

        case .aboutHeader:
            HStack(alignment: .center, spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 56, height: 56)

                VStack(alignment: .leading, spacing: 2.5) {
                    Text(item.title.isEmpty ? store.blueprint.appName : item.title)
                        .font(.title2.weight(.semibold))
                    Text("Version \(item.versionText ?? "1.0.0 (1)")")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - Bindings

    private func boolBinding(for item: BlueprintItem) -> Binding<Bool> {
        Binding(
            get: { store.runtime.boolValue(for: item) },
            set: { store.runtime.boolValues[item.id] = $0 }
        )
    }

    private func optionBinding(for item: BlueprintItem, fallback: String) -> Binding<String> {
        Binding(
            get: {
                let current = store.runtime.optionValue(for: item)
                return current.isEmpty ? fallback : current
            },
            set: { store.runtime.optionValues[item.id] = $0 }
        )
    }

    private func doubleBinding(for item: BlueprintItem) -> Binding<Double> {
        Binding(
            get: { store.runtime.doubleValue(for: item) },
            set: { store.runtime.doubleValues[item.id] = $0 }
        )
    }

    private func normalizedOptions(for item: BlueprintItem, fallback: [String]) -> [NamedSegmentOption] {
        let labels = (item.options?.isEmpty == false) ? item.options! : fallback
        return labels.enumerated().map { NamedSegmentOption(id: "\($0.offset)-\($0.element)", label: $0.element) }
    }

    private func segmentedBinding(
        for item: BlueprintItem,
        options: [NamedSegmentOption]
    ) -> Binding<NamedSegmentOption> {
        Binding(
            get: {
                let current = store.runtime.optionValue(for: item)
                return options.first(where: { $0.label == current }) ?? options[0]
            },
            set: { newValue in
                store.runtime.optionValues[item.id] = newValue.label
            }
        )
    }
}

private struct NamedSegmentOption: Hashable, Identifiable {
    let id: String
    let label: String
}

// MARK: - Blueprint-Parameterized Companion Subviews (Matching SettingsUI Visual Specs)

private struct BlueprintShortcutPreviewRow: View {
    let title: String
    let description: String?
    let defaultShortcut: String
    @Binding var currentShortcut: String

    @State private var isHovered = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        let isCustom = currentShortcut != defaultShortcut
        HStack(spacing: 12) {
            SettingsRowTitle(
                title: LocalizedStringKey(title),
                description: description.flatMap { $0.isEmpty ? nil : LocalizedStringKey($0) }
            )
            Spacer(minLength: 12)
            HStack(spacing: 8) {
                if isCustom && isHovered {
                    Button {
                        currentShortcut = defaultShortcut
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(Color.primary.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 4) {
                    Spacer(minLength: 0)
                    Text(currentShortcut.isEmpty ? "Record Shortcut" : currentShortcut)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(currentShortcut.isEmpty ? .tertiary : .primary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if !currentShortcut.isEmpty {
                        Button {
                            currentShortcut = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 9)
                .frame(width: 136, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill((dark ? Color.white : Color.black).opacity(dark ? 0.10 : 0.055))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(
                            (dark ? Color.white : Color.black).opacity(dark ? 0.12 : 0.09),
                            lineWidth: 0.5
                        )
                )
            }
        }
        .onHover { isHovered = $0 }
    }
}

private struct BlueprintStorageBarView: View {
    let title: String
    let primaryLabel: String
    let primaryBytes: Int64
    let secondaryLabel: String
    let secondaryBytes: Int64
    let itemCount: Int

    @Environment(\.colorScheme) private var colorScheme
    private let primaryColor = Color(red: 0.69, green: 0.32, blue: 0.87)
    private let secondaryColor = Color(red: 1.00, green: 0.58, blue: 0.00)

    var body: some View {
        let total = max(0, primaryBytes + secondaryBytes)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 13))
                    .foregroundStyle(.primary)
                Spacer(minLength: 12)
                Text(verbatim: "\(formatBytes(total)) · \(itemCount.formatted()) items")
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            GeometryReader { proxy in
                let width = max(1, proxy.size.width)
                let (w1, w2) = segmentWidths(a: primaryBytes, b: secondaryBytes, totalWidth: width)
                HStack(spacing: w1 > 0 && w2 > 0 ? 1.5 : 0) {
                    if w1 > 0 { Rectangle().fill(primaryColor).frame(width: w1) }
                    if w2 > 0 { Rectangle().fill(secondaryColor).frame(width: w2) }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.07))
                .clipShape(Capsule(style: .continuous))
            }
            .frame(height: 8)

            HStack(spacing: 16) {
                legend(color: primaryColor, label: primaryLabel, bytes: primaryBytes)
                legend(color: secondaryColor, label: secondaryLabel, bytes: secondaryBytes)
                Spacer(minLength: 0)
            }
        }
        .padding(.vertical, 2)
    }

    private func legend(color: Color, label: String, bytes: Int64) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(verbatim: "\(label) \(formatBytes(bytes))")
                .font(.system(size: 11.5).monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private func segmentWidths(a: Int64, b: Int64, totalWidth: CGFloat) -> (CGFloat, CGFloat) {
        let sum = a + b
        guard sum > 0 else { return (0, 0) }
        let minSliver: CGFloat = 6
        let hasA = a > 0
        let hasB = b > 0
        let gap: CGFloat = (hasA && hasB) ? 1.5 : 0
        let avail = max(0, totalWidth - gap)
        if hasA && !hasB { return (avail, 0) }
        if !hasA && hasB { return (0, avail) }
        let rawA = avail * CGFloat(Double(a) / Double(sum))
        let w1 = min(avail - minSliver, max(minSliver, rawA))
        return (w1, max(minSliver, avail - w1))
    }

    private func formatBytes(_ bytes: Int64) -> String {
        if bytes <= 0 { return "0 KB" }
        let f = ByteCountFormatter()
        f.countStyle = .file
        f.allowedUnits = [.useKB, .useMB, .useGB, .useTB]
        return f.string(fromByteCount: bytes)
    }
}

private struct BlueprintAppListView: View {
    @Binding var apps: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if apps.isEmpty {
                Text("No applications")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(apps, id: \.self) { bundleID in
                    HStack(spacing: 10) {
                        let url = AppIconCache.applicationURL(forBundleIdentifier: bundleID)
                        Image(nsImage: url.map { AppIconCache.icon(forFile: $0.path) }
                            ?? NSWorkspace.shared.icon(for: .applicationBundle))
                            .resizable()
                            .frame(width: 22, height: 22)
                        Text(displayName(for: bundleID, url: url))
                            .font(.body)
                            .lineLimit(1)
                        Spacer(minLength: 12)
                        Button {
                            apps.removeAll { $0 == bundleID }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                    }
                    if bundleID != apps.last {
                        Divider()
                    }
                }
            }

            Divider()

            Button(action: addApp) {
                Label("Add Application…", systemImage: "plus")
            }
            .buttonStyle(.borderless)
        }
    }

    private func displayName(for bundleID: String, url: URL?) -> String {
        guard let url else { return bundleID }
        if let bundle = Bundle(url: url),
           let name = bundle.localizedInfoDictionary?["CFBundleDisplayName"] as? String
            ?? bundle.infoDictionary?["CFBundleDisplayName"] as? String
            ?? bundle.localizedInfoDictionary?["CFBundleName"] as? String
            ?? bundle.infoDictionary?["CFBundleName"] as? String
        {
            return name
        }
        return FileManager.default.displayName(atPath: url.path)
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.prompt = "Add"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            if let bid = Bundle(url: url)?.bundleIdentifier, !apps.contains(bid) {
                apps.append(bid)
            }
        }
    }
}

private struct BlueprintUpdateBannerView: View {
    let appName: String
    let item: BlueprintItem
    @Binding var channel: String
    let isChecking: Bool
    let onCheckNow: () -> Void
    let onOpenSheet: () -> Void

    var body: some View {
        let channels = (item.options?.isEmpty == false) ? item.options! : ["Stable", "Beta"]
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                ZStack(alignment: .bottomTrailing) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 40, height: 40)

                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: isChecking
                                        ? [Color(red: 0.35, green: 0.68, blue: 1.0), Color(red: 0.08, green: 0.44, blue: 0.96)]
                                        : [Color(red: 0.56, green: 0.89, blue: 0.30), Color(red: 0.09, green: 0.65, blue: 0.05)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        Image(systemName: isChecking ? "arrow.trianglehead.2.clockwise" : "checkmark.circle")
                            .font(.system(size: isChecking ? 10.5 : 13.5, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 17.5, height: 17.5)
                    .shadow(color: .black.opacity(0.26), radius: 2, y: 1)
                    .offset(x: -1.5, y: -3.0)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(isChecking ? "Checking for updates…" : "\(appName) is up to date")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(isChecking ? "Checking for a new version" : "Last checked just now")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 10)

                Button(isChecking ? "Checking…" : "Check Now", action: onCheckNow)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.regular)
                    .disabled(isChecking)
            }
            .padding(.top, -2)
            .padding(.bottom, 8)

            Divider()

            HStack(spacing: 8) {
                Text("Release Channel")
                    .font(.system(size: 13))
                    .foregroundStyle(.primary)
                Spacer(minLength: 10)
                Picker("Release Channel", selection: $channel) {
                    ForEach(channels, id: \.self) { opt in
                        Text(opt).tag(opt)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .fixedSize()

                if let sheetItems = item.sheetItems, !sheetItems.isEmpty {
                    Button(action: onOpenSheet) {
                        Image(systemName: "info.circle")
                            .font(.system(size: 15, weight: .regular))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 8)
            .padding(.bottom, -2)
        }
    }
}

private struct BlueprintOptionsSheet: View {
    let item: BlueprintItem
    @Bindable var runtime: BlueprintRuntimeState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let rows = item.sheetItems ?? []
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { idx, row in
                    let isEnabled: Bool = {
                        guard let dep = row.enabledWhen else { return true }
                        return runtime.sheetBoolValues[dep] ?? true
                    }()

                    HStack(alignment: .center, spacing: 14) {
                        SettingsRowTitle(
                            title: LocalizedStringKey(row.title),
                            description: row.description.map { LocalizedStringKey($0) }
                        )
                        Spacer(minLength: 12)
                        Toggle(
                            row.title,
                            isOn: Binding(
                                get: { runtime.sheetBoolValues[row.id] ?? row.defaultBool },
                                set: { runtime.sheetBoolValues[row.id] = $0 }
                            )
                        )
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .disabled(!isEnabled)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .opacity(isEnabled ? 1 : 0.5)

                    if idx < rows.count - 1 {
                        Rectangle()
                            .fill(Color.primary.opacity(0.08))
                            .frame(height: 0.5)
                            .padding(.horizontal, 14)
                    }
                }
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
                Button("Done") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .frame(width: 436)
    }
}
