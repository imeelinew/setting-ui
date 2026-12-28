import AppKit
import Observation
import SwiftUI

enum StudioMode: String, CaseIterable, Identifiable {
    case design = "Design"
    case preview = "Preview"

    var id: String { rawValue }
}

enum StudioSelection: Equatable, Hashable {
    case app
    case tab(String)
    case section(tabID: String, sectionID: String)
    case item(tabID: String, sectionID: String, itemID: String)

    var tabID: String? {
        switch self {
        case .app: return nil
        case .tab(let id): return id
        case .section(let tabID, _): return tabID
        case .item(let tabID, _, _): return tabID
        }
    }
}

/// String-encoded drag-and-drop payload so cross-pane SwiftUI dragging works reliably without custom UTTypes.
enum StudioDragPayload {
    case palette(BlueprintControlType)
    case item(String)
    case section(String)
    case tab(String)

    var rawValue: String {
        switch self {
        case .palette(let type): return "settingsui-palette:\(type.rawValue)"
        case .item(let id): return "settingsui-item:\(id)"
        case .section(let id): return "settingsui-section:\(id)"
        case .tab(let id): return "settingsui-tab:\(id)"
        }
    }

    init?(rawValue: String) {
        if let rest = rawValue.strippingPrefix("settingsui-palette:"),
           let type = BlueprintControlType(rawValue: rest)
        {
            self = .palette(type)
        } else if let rest = rawValue.strippingPrefix("settingsui-item:") {
            self = .item(rest)
        } else if let rest = rawValue.strippingPrefix("settingsui-section:") {
            self = .section(rest)
        } else if let rest = rawValue.strippingPrefix("settingsui-tab:") {
            self = .tab(rest)
        } else {
            return nil
        }
    }
}

private extension String {
    func strippingPrefix(_ prefix: String) -> String? {
        guard hasPrefix(prefix) else { return nil }
        return String(dropFirst(prefix.count))
    }
}

struct AgentSessionContext: Sendable {
    let blueprintURL: URL
    let sessionResultURL: URL
}

/// Interactive runtime state for Preview mode so every rendered blueprint control genuinely works.
@MainActor
@Observable
final class BlueprintRuntimeState {
    var boolValues: [String: Bool] = [:]
    var optionValues: [String: String] = [:]
    var doubleValues: [String: Double] = [:]
    var appLists: [String: [String]] = [:]
    var shortcutStrings: [String: String] = [:]
    var clearedStorageIDs: Set<String> = []
    var checkingUpdateIDs: Set<String> = []
    var sheetBoolValues: [String: Bool] = [:]

    func syncDefaults(from blueprint: SettingsBlueprint) {
        for tab in blueprint.tabs {
            for section in tab.sections {
                for item in section.items {
                    if boolValues[item.id] == nil, let v = item.defaultBool {
                        boolValues[item.id] = v
                    }
                    if optionValues[item.id] == nil {
                        if let def = item.defaultOption {
                            optionValues[item.id] = def
                        } else if let first = item.options?.first {
                            optionValues[item.id] = first
                        }
                    }
                    if doubleValues[item.id] == nil {
                        doubleValues[item.id] = item.defaultValue ?? item.detent ?? 0.5
                    }
                    if appLists[item.id] == nil {
                        appLists[item.id] = item.sampleApps ?? []
                    }
                    if shortcutStrings[item.id] == nil {
                        shortcutStrings[item.id] = item.defaultShortcut ?? ""
                    }
                    if let sheetItems = item.sheetItems {
                        for sheetItem in sheetItems where sheetBoolValues[sheetItem.id] == nil {
                            sheetBoolValues[sheetItem.id] = sheetItem.defaultBool
                        }
                    }
                }
            }
        }
    }

    func reset(from blueprint: SettingsBlueprint) {
        boolValues.removeAll()
        optionValues.removeAll()
        doubleValues.removeAll()
        appLists.removeAll()
        shortcutStrings.removeAll()
        clearedStorageIDs.removeAll()
        checkingUpdateIDs.removeAll()
        sheetBoolValues.removeAll()
        syncDefaults(from: blueprint)
    }

    func boolValue(for item: BlueprintItem) -> Bool {
        boolValues[item.id] ?? item.defaultBool ?? false
    }

    func optionValue(for item: BlueprintItem) -> String {
        let options = item.options ?? []
        if let current = optionValues[item.id], options.isEmpty || options.contains(current) {
            return current
        }
        if let def = item.defaultOption, options.isEmpty || options.contains(def) {
            return def
        }
        return options.first ?? ""
    }

    func doubleValue(for item: BlueprintItem) -> Double {
        doubleValues[item.id] ?? item.defaultValue ?? item.detent ?? 0.5
    }

    func isEnabled(_ item: BlueprintItem, in tab: BlueprintTab) -> Bool {
        guard let depID = item.enabledWhen, !depID.isEmpty else { return true }
        let allItems = tab.sections.flatMap(\.items)
        guard let provider = allItems.first(where: { $0.id == depID }) else { return true }
        return boolValue(for: provider)
    }
}

@MainActor
@Observable
final class StudioStore {
    var blueprint: SettingsBlueprint {
        didSet {
            runtime.syncDefaults(from: blueprint)
            reconcileSelection()
        }
    }

    var mode: StudioMode = .design
    var selection: StudioSelection = .app
    var selectedTabID: String
    var searchQuery: String = ""
    var previewSchemeOverride: ColorScheme? = nil
    var fileURL: URL? = nil
    var isDirty: Bool = false
    var statusBanner: String? = nil
    var showingHandoffSheet: Bool = false
    var showingValidationPopover: Bool = false

    let runtime = BlueprintRuntimeState()
    let agentSession: AgentSessionContext?

    private var backStack: [String] = []
    private var forwardStack: [String] = []
    private var undoStack: [SettingsBlueprint] = []
    private var redoStack: [SettingsBlueprint] = []
    private var lastWrittenData: Data?

    @ObservationIgnored private var fileWatcher: DispatchSourceFileSystemObject?
    @ObservationIgnored private var watchedFileDescriptor: CInt = -1
    @ObservationIgnored private var statusClearTask: Task<Void, Never>?

    var canGoBack: Bool { !backStack.isEmpty }
    var canGoForward: Bool { !forwardStack.isEmpty }
    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var isAgentSession: Bool { agentSession != nil }

    var validationIssues: [BlueprintValidationIssue] {
        blueprint.validate()
    }

    var errorCount: Int {
        validationIssues.filter { $0.severity == .error }.count
    }

    var warningCount: Int {
        validationIssues.filter { $0.severity == .warning }.count
    }

    var activeTab: BlueprintTab? {
        blueprint.tabs.first { $0.id == selectedTabID } ?? blueprint.tabs.first
    }

    init(
        blueprint: SettingsBlueprint = BlueprintPreset.fullReference.makeBlueprint(),
        fileURL: URL? = nil,
        agentSession: AgentSessionContext? = nil
    ) {
        self.blueprint = blueprint
        self.selectedTabID = blueprint.tabs.first?.id ?? "general"
        self.selection = blueprint.tabs.first.map { .tab($0.id) } ?? .app
        self.fileURL = fileURL ?? agentSession?.blueprintURL
        self.agentSession = agentSession
        self.runtime.syncDefaults(from: blueprint)
        if let url = self.fileURL {
            startWatchingFile(at: url)
        }
    }

    isolated deinit {
        stopWatchingFile()
    }

    // MARK: - Navigation

    func selectTab(_ tabID: String, recordHistory: Bool = true, updateSelection: Bool = true) {
        guard blueprint.tabs.contains(where: { $0.id == tabID }) else { return }
        if tabID != selectedTabID {
            if recordHistory {
                backStack.append(selectedTabID)
                forwardStack.removeAll()
            }
            selectedTabID = tabID
        }
        if updateSelection {
            selection = .tab(tabID)
        }
    }

    func goBack() {
        guard let prev = backStack.popLast(),
              blueprint.tabs.contains(where: { $0.id == prev })
        else { return }
        forwardStack.append(selectedTabID)
        selectedTabID = prev
        if mode == .design { selection = .tab(prev) }
    }

    func goForward() {
        guard let next = forwardStack.popLast(),
              blueprint.tabs.contains(where: { $0.id == next })
        else { return }
        backStack.append(selectedTabID)
        selectedTabID = next
        if mode == .design { selection = .tab(next) }
    }

    func focusIssue(_ issue: BlueprintValidationIssue) {
        if let tabID = issue.tabID {
            selectTab(tabID, recordHistory: false, updateSelection: false)
            if let itemID = issue.itemID,
               let tab = blueprint.tabs.first(where: { $0.id == tabID }),
               let section = tab.sections.first(where: { $0.items.contains(where: { $0.id == itemID }) })
            {
                selection = .item(tabID: tabID, sectionID: section.id, itemID: itemID)
            } else {
                selection = .tab(tabID)
            }
        } else {
            selection = .app
        }
        mode = .design
    }

    // MARK: - Undo / Redo & Mutation Pipeline

    func mutate(_ transform: (inout SettingsBlueprint) -> Void) {
        let snapshot = blueprint
        var next = blueprint
        transform(&next)
        guard next != snapshot else { return }
        undoStack.append(snapshot)
        if undoStack.count > 80 { undoStack.removeFirst() }
        redoStack.removeAll()
        blueprint = next
        isDirty = true
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(blueprint)
        blueprint = previous
        isDirty = true
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(blueprint)
        blueprint = next
        isDirty = true
    }

    func applyPreset(_ preset: BlueprintPreset) {
        mutate { bp in
            bp = preset.makeBlueprint()
        }
        runtime.reset(from: blueprint)
        if let first = blueprint.tabs.first {
            selectedTabID = first.id
            selection = .tab(first.id)
        }
        showBanner("Loaded template: \(preset.rawValue)")
    }

    // MARK: - Tab Mutations

    func addTab() {
        let existingIDs = Set(blueprint.tabs.map(\.id))
        let newID = Self.uniqueSlug(base: "tab", existing: existingIDs)
        let nextGroup = blueprint.tabs.map(\.group).max() ?? 0
        let presetPalette = BadgeColorPreset.allCases
        let preset = presetPalette[blueprint.tabs.count % presetPalette.count]
        let newTab = BlueprintTab(
            id: newID,
            title: "New Tab",
            group: nextGroup,
            symbol: "slider.horizontal.3",
            badgePreset: preset,
            sections: [
                BlueprintSection(
                    id: "\(newID)-section",
                    title: "Options",
                    footer: nil,
                    items: []
                ),
            ]
        )
        mutate { $0.tabs.append(newTab) }
        selectTab(newID)
    }

    func duplicateTab(_ tabID: String) {
        guard let index = blueprint.tabs.firstIndex(where: { $0.id == tabID }) else { return }
        let source = blueprint.tabs[index]
        let existingTabIDs = Set(blueprint.tabs.map(\.id))
        let existingItemIDs = Set(blueprint.tabs.flatMap { $0.sections.flatMap { $0.items.map(\.id) } })
        var usedItemIDs = existingItemIDs
        let newTabID = Self.uniqueSlug(base: source.id, existing: existingTabIDs)

        let copiedSections: [BlueprintSection] = source.sections.enumerated().map { sIdx, sec in
            let copiedItems: [BlueprintItem] = sec.items.map { item in
                var copy = item
                let newID = Self.uniqueSlug(base: item.id, existing: usedItemIDs)
                usedItemIDs.insert(newID)
                copy.id = newID
                return copy
            }
            return BlueprintSection(
                id: "\(newTabID)-sec-\(sIdx + 1)",
                title: sec.title,
                footer: sec.footer,
                items: copiedItems
            )
        }

        let copyTab = BlueprintTab(
            id: newTabID,
            title: "\(source.title) Copy",
            group: source.group,
            symbol: source.symbol,
            badgePreset: source.badgePreset,
            sections: copiedSections
        )
        mutate { $0.tabs.insert(copyTab, at: index + 1) }
        selectTab(newTabID)
    }

    func deleteTab(_ tabID: String) {
        guard blueprint.tabs.count > 1,
              let index = blueprint.tabs.firstIndex(where: { $0.id == tabID })
        else { return }
        mutate { $0.tabs.remove(at: index) }
        let fallback = blueprint.tabs[min(index, blueprint.tabs.count - 1)]
        selectTab(fallback.id, recordHistory: false)
    }

    func moveTab(_ sourceID: String, before targetID: String) {
        guard sourceID != targetID,
              let fromIdx = blueprint.tabs.firstIndex(where: { $0.id == sourceID }),
              let targetIdx = blueprint.tabs.firstIndex(where: { $0.id == targetID })
        else { return }
        let targetGroup = blueprint.tabs[targetIdx].group
        mutate { bp in
            var moved = bp.tabs.remove(at: fromIdx)
            moved.group = targetGroup
            let insertIndex = bp.tabs.firstIndex(where: { $0.id == targetID }) ?? bp.tabs.count
            bp.tabs.insert(moved, at: insertIndex)
        }
    }

    // MARK: - Section Mutations

    func addSection(in tabID: String, title: String = "New Section") {
        guard let tabIndex = blueprint.tabs.firstIndex(where: { $0.id == tabID }) else { return }
        let existingSecIDs = Set(blueprint.tabs[tabIndex].sections.map(\.id))
        let secID = Self.uniqueSlug(base: "\(tabID)Section", existing: existingSecIDs)
        let newSection = BlueprintSection(id: secID, title: title, footer: nil, items: [])
        mutate { $0.tabs[tabIndex].sections.append(newSection) }
        selection = .section(tabID: tabID, sectionID: secID)
    }

    func deleteSection(_ sectionID: String, in tabID: String) {
        guard let tabIndex = blueprint.tabs.firstIndex(where: { $0.id == tabID }),
              let secIndex = blueprint.tabs[tabIndex].sections.firstIndex(where: { $0.id == sectionID })
        else { return }
        mutate { $0.tabs[tabIndex].sections.remove(at: secIndex) }
        selection = .tab(tabID)
    }

    func moveSection(_ sectionID: String, in tabID: String, offset: Int) {
        guard let tabIndex = blueprint.tabs.firstIndex(where: { $0.id == tabID }),
              let secIndex = blueprint.tabs[tabIndex].sections.firstIndex(where: { $0.id == sectionID })
        else { return }
        let target = secIndex + offset
        guard target >= 0, target < blueprint.tabs[tabIndex].sections.count else { return }
        mutate { bp in
            let section = bp.tabs[tabIndex].sections.remove(at: secIndex)
            bp.tabs[tabIndex].sections.insert(section, at: target)
        }
    }

    func moveSection(_ sourceID: String, before targetID: String, in tabID: String) {
        guard sourceID != targetID,
              let tabIndex = blueprint.tabs.firstIndex(where: { $0.id == tabID }),
              let fromIdx = blueprint.tabs[tabIndex].sections.firstIndex(where: { $0.id == sourceID })
        else { return }
        mutate { bp in
            let moved = bp.tabs[tabIndex].sections.remove(at: fromIdx)
            let destIdx = bp.tabs[tabIndex].sections.firstIndex(where: { $0.id == targetID })
                ?? bp.tabs[tabIndex].sections.count
            bp.tabs[tabIndex].sections.insert(moved, at: destIdx)
        }
    }

    // MARK: - Item Mutations

    @discardableResult
    func insertNewItem(
        type: BlueprintControlType,
        in tabID: String? = nil,
        sectionID: String? = nil,
        beforeItemID: String? = nil
    ) -> String? {
        let resolvedTabID = tabID ?? selectedTabID
        guard let tabIndex = blueprint.tabs.firstIndex(where: { $0.id == resolvedTabID }) else { return nil }

        let allItemIDs = Set(blueprint.tabs.flatMap { $0.sections.flatMap { $0.items.map(\.id) } })
        let newItemID = Self.uniqueSlug(base: type.rawValue, existing: allItemIDs)
        var newItem = type.makeDefaultItem(id: newItemID)
        if type == .aboutHeader {
            newItem.title = blueprint.appName
        }

        var targetSecID = sectionID
        if targetSecID == nil {
            if case .section(let selTab, let selSec) = selection, selTab == resolvedTabID {
                targetSecID = selSec
            } else if case .item(let selTab, let selSec, _) = selection, selTab == resolvedTabID {
                targetSecID = selSec
            } else {
                targetSecID = blueprint.tabs[tabIndex].sections.last?.id
            }
        }

        mutate { bp in
            let secIdx: Int
            if let wanted = targetSecID,
               let found = bp.tabs[tabIndex].sections.firstIndex(where: { $0.id == wanted })
            {
                secIdx = found
            } else {
                let secID = Self.uniqueSlug(
                    base: "\(resolvedTabID)Section",
                    existing: Set(bp.tabs[tabIndex].sections.map(\.id))
                )
                bp.tabs[tabIndex].sections.append(
                    BlueprintSection(id: secID, title: "Settings", footer: nil, items: [])
                )
                secIdx = bp.tabs[tabIndex].sections.count - 1
                targetSecID = secID
            }

            if let beforeItemID,
               let beforeIdx = bp.tabs[tabIndex].sections[secIdx].items.firstIndex(where: { $0.id == beforeItemID })
            {
                bp.tabs[tabIndex].sections[secIdx].items.insert(newItem, at: beforeIdx)
            } else {
                bp.tabs[tabIndex].sections[secIdx].items.append(newItem)
            }
        }

        if let finalSecID = targetSecID ?? blueprint.tabs[tabIndex].sections.last?.id {
            selection = .item(tabID: resolvedTabID, sectionID: finalSecID, itemID: newItemID)
        }
        return newItemID
    }

    func duplicateItem(_ itemID: String, in tabID: String, sectionID: String) {
        guard let tabIdx = blueprint.tabs.firstIndex(where: { $0.id == tabID }),
              let secIdx = blueprint.tabs[tabIdx].sections.firstIndex(where: { $0.id == sectionID }),
              let itemIdx = blueprint.tabs[tabIdx].sections[secIdx].items.firstIndex(where: { $0.id == itemID })
        else { return }
        let allIDs = Set(blueprint.tabs.flatMap { $0.sections.flatMap { $0.items.map(\.id) } })
        var copy = blueprint.tabs[tabIdx].sections[secIdx].items[itemIdx]
        copy.id = Self.uniqueSlug(base: copy.id, existing: allIDs)
        copy.title = "\(copy.title) Copy"
        mutate { bp in
            bp.tabs[tabIdx].sections[secIdx].items.insert(copy, at: itemIdx + 1)
        }
        selection = .item(tabID: tabID, sectionID: sectionID, itemID: copy.id)
    }

    func deleteItem(_ itemID: String, in tabID: String, sectionID: String) {
        guard let tabIdx = blueprint.tabs.firstIndex(where: { $0.id == tabID }),
              let secIdx = blueprint.tabs[tabIdx].sections.firstIndex(where: { $0.id == sectionID }),
              let itemIdx = blueprint.tabs[tabIdx].sections[secIdx].items.firstIndex(where: { $0.id == itemID })
        else { return }
        mutate { bp in
            bp.tabs[tabIdx].sections[secIdx].items.remove(at: itemIdx)
            // Clear any dangling enabledWhen references pointing to deleted item
            for s in bp.tabs[tabIdx].sections.indices {
                for i in bp.tabs[tabIdx].sections[s].items.indices {
                    if bp.tabs[tabIdx].sections[s].items[i].enabledWhen == itemID {
                        bp.tabs[tabIdx].sections[s].items[i].enabledWhen = nil
                    }
                }
            }
        }
        selection = .section(tabID: tabID, sectionID: sectionID)
    }

    func moveItem(_ itemID: String, in tabID: String, sectionID: String, offset: Int) {
        guard let tabIdx = blueprint.tabs.firstIndex(where: { $0.id == tabID }),
              let secIdx = blueprint.tabs[tabIdx].sections.firstIndex(where: { $0.id == sectionID }),
              let itemIdx = blueprint.tabs[tabIdx].sections[secIdx].items.firstIndex(where: { $0.id == itemID })
        else { return }
        let dest = itemIdx + offset
        guard dest >= 0, dest < blueprint.tabs[tabIdx].sections[secIdx].items.count else { return }
        mutate { bp in
            let moved = bp.tabs[tabIdx].sections[secIdx].items.remove(at: itemIdx)
            bp.tabs[tabIdx].sections[secIdx].items.insert(moved, at: dest)
        }
    }

    func moveItem(_ sourceItemID: String, toTab tabID: String, sectionID: String, beforeItemID: String?) {
        guard sourceItemID != beforeItemID,
              let destTabIdx = blueprint.tabs.firstIndex(where: { $0.id == tabID }),
              let destSecIdx = blueprint.tabs[destTabIdx].sections.firstIndex(where: { $0.id == sectionID })
        else { return }

        var located: (tabIdx: Int, secIdx: Int, itemIdx: Int)?
        outer: for t in blueprint.tabs.indices {
            for s in blueprint.tabs[t].sections.indices {
                if let i = blueprint.tabs[t].sections[s].items.firstIndex(where: { $0.id == sourceItemID }) {
                    located = (t, s, i)
                    break outer
                }
            }
        }
        guard let loc = located else { return }

        mutate { bp in
            let moved = bp.tabs[loc.tabIdx].sections[loc.secIdx].items.remove(at: loc.itemIdx)
            let targetSecIndex = bp.tabs[destTabIdx].sections.firstIndex(where: { $0.id == sectionID }) ?? destSecIdx
            if let beforeItemID,
               let beforeIdx = bp.tabs[destTabIdx].sections[targetSecIndex].items.firstIndex(where: { $0.id == beforeItemID })
            {
                bp.tabs[destTabIdx].sections[targetSecIndex].items.insert(moved, at: beforeIdx)
            } else {
                bp.tabs[destTabIdx].sections[targetSecIndex].items.append(moved)
            }
        }
        selection = .item(tabID: tabID, sectionID: sectionID, itemID: sourceItemID)
    }

    func handleDrop(payloadString: String, tabID: String, sectionID: String, beforeItemID: String? = nil) -> Bool {
        guard let payload = StudioDragPayload(rawValue: payloadString) else { return false }
        switch payload {
        case .palette(let controlType):
            insertNewItem(type: controlType, in: tabID, sectionID: sectionID, beforeItemID: beforeItemID)
            return true
        case .item(let sourceItemID):
            moveItem(sourceItemID, toTab: tabID, sectionID: sectionID, beforeItemID: beforeItemID)
            return true
        case .section(let sourceSectionID):
            moveSection(sourceSectionID, before: sectionID, in: tabID)
            return true
        case .tab:
            return false
        }
    }

    // MARK: - File I/O & External Live Reload

    func openBlueprintPanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.json]
        panel.prompt = "Open Blueprint"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        loadBlueprint(from: url)
    }

    func loadBlueprint(from url: URL) {
        do {
            let data = try Data(contentsOf: url)
            let decoded = try SettingsBlueprint.decode(from: data)
            blueprint = decoded
            fileURL = url
            isDirty = false
            undoStack.removeAll()
            redoStack.removeAll()
            runtime.reset(from: decoded)
            if let first = decoded.tabs.first {
                selectedTabID = first.id
                selection = .tab(first.id)
            }
            startWatchingFile(at: url)
            showBanner("Opened \(url.lastPathComponent)")
        } catch {
            showBanner("Failed to open JSON: \(error.localizedDescription)")
        }
    }

    @discardableResult
    func saveBlueprint(forcePanel: Bool = false) -> URL? {
        let destination: URL
        if !forcePanel, let existing = fileURL {
            destination = existing
        } else {
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.json]
            panel.nameFieldStringValue = fileURL?.lastPathComponent ?? "settings-ui.json"
            panel.prompt = "Save Blueprint"
            guard panel.runModal() == .OK, let url = panel.url else { return nil }
            destination = url
        }

        do {
            let text = try blueprint.encodedJSONString()
            let data = Data(text.utf8)
            try FileManager.default.createDirectory(
                at: destination.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            lastWrittenData = data
            try data.write(to: destination, options: .atomic)
            fileURL = destination
            isDirty = false
            startWatchingFile(at: destination)
            showBanner("Saved \(destination.lastPathComponent)")
            return destination
        } catch {
            showBanner("Save failed: \(error.localizedDescription)")
            return nil
        }
    }

    func copyAgentPrompt() {
        let prompt = blueprint.agentHandoffPrompt(blueprintPath: fileURL?.path)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(prompt, forType: .string)
        showBanner("Copied AI Agent handoff prompt & blueprint")
    }

    func copyBlueprintJSON() {
        guard let json = try? blueprint.encodedJSONString() else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(json, forType: .string)
        showBanner("Copied blueprint JSON")
    }

    func completeAgentSession(applied: Bool) {
        guard let session = agentSession else { return }
        if applied {
            _ = saveBlueprint(forcePanel: false)
        }
        struct SessionResult: Encodable {
            let status: String
            let blueprintPath: String
            let tabCount: Int
            let controlCount: Int
            let errorCount: Int
            let warningCount: Int
        }
        let result = SessionResult(
            status: applied ? "applied" : "cancelled",
            blueprintPath: session.blueprintURL.path,
            tabCount: blueprint.tabs.count,
            controlCount: blueprint.totalControlCount,
            errorCount: errorCount,
            warningCount: warningCount
        )
        if let data = try? SettingsBlueprint.encoder.encode(result) {
            try? data.write(to: session.sessionResultURL, options: .atomic)
        }
        NSApp.terminate(nil)
    }

    func showBanner(_ message: String) {
        statusBanner = message
        statusClearTask?.cancel()
        statusClearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3.0))
            guard let self, !Task.isCancelled else { return }
            self.statusBanner = nil
        }
    }

    // MARK: - Private Helpers

    private func reconcileSelection() {
        if !blueprint.tabs.contains(where: { $0.id == selectedTabID }),
           let first = blueprint.tabs.first
        {
            selectedTabID = first.id
        }
        switch selection {
        case .app:
            break
        case .tab(let id):
            if !blueprint.tabs.contains(where: { $0.id == id }) {
                selection = blueprint.tabs.first.map { .tab($0.id) } ?? .app
            }
        case .section(let tabID, let secID):
            guard let tab = blueprint.tabs.first(where: { $0.id == tabID }),
                  tab.sections.contains(where: { $0.id == secID })
            else {
                selection = .tab(selectedTabID)
                return
            }
        case .item(let tabID, let secID, let itemID):
            guard let tab = blueprint.tabs.first(where: { $0.id == tabID }),
                  let sec = tab.sections.first(where: { $0.id == secID }),
                  sec.items.contains(where: { $0.id == itemID })
            else {
                selection = .tab(selectedTabID)
                return
            }
        }
    }

    private func startWatchingFile(at url: URL) {
        stopWatchingFile()
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }
        watchedFileDescriptor = fd
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename, .extend],
            queue: .main
        )
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                self?.reloadWatchedFileIfExternal(url: url)
            }
        }
        source.setCancelHandler {
            close(fd)
        }
        fileWatcher = source
        source.resume()
    }

    private func stopWatchingFile() {
        fileWatcher?.cancel()
        fileWatcher = nil
        watchedFileDescriptor = -1
    }

    private func reloadWatchedFileIfExternal(url: URL) {
        guard let data = try? Data(contentsOf: url) else { return }
        if data == lastWrittenData {
            lastWrittenData = nil
            return
        }
        guard let decoded = try? SettingsBlueprint.decode(from: data),
              decoded != blueprint
        else { return }
        blueprint = decoded
        isDirty = false
        showBanner("Reloaded external update from \(url.lastPathComponent)")
        // Re-arm watcher in case the external writer used atomic replace (rename)
        startWatchingFile(at: url)
    }

    static func uniqueSlug(base: String, existing: Set<String>) -> String {
        let cleaned = base.filter { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
        let root = cleaned.isEmpty ? "item" : cleaned
        if !existing.contains(root) { return root }
        var counter = 2
        while existing.contains("\(root)\(counter)") {
            counter += 1
        }
        return "\(root)\(counter)"
    }
}
