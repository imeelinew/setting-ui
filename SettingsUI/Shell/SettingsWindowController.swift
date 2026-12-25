import AppKit
import Carbon.HIToolbox
import Observation
import SwiftUI

@MainActor
@Observable
final class SettingsNavigationModel {
    var selectedTab: SettingsTab = .general
    var searchQuery: String = ""
    private var backStack: [SettingsTab] = []
    private var forwardStack: [SettingsTab] = []

    var canGoBack: Bool { !backStack.isEmpty }
    var canGoForward: Bool { !forwardStack.isEmpty }

    func select(_ tab: SettingsTab, recordHistory: Bool = true) {
        guard tab != selectedTab else { return }
        if recordHistory {
            backStack.append(selectedTab)
            forwardStack.removeAll()
        }
        selectedTab = tab
    }

    func goBack() {
        guard let previous = backStack.popLast() else { return }
        forwardStack.append(selectedTab)
        selectedTab = previous
    }

    func goForward() {
        guard let next = forwardStack.popLast() else { return }
        backStack.append(selectedTab)
        selectedTab = next
    }
}

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let defaultSize = NSSize(width: 780, height: 560)
    static let minWindowSize = NSSize(width: 720, height: 480)
    static let maxWindowSize = NSSize(width: 960, height: 760)

    private let settings: DemoSettings
    private let navigation = SettingsNavigationModel()
    private var window: NSWindow?

    init(settings: DemoSettings) {
        self.settings = settings
        super.init()
    }

    func show(tab: SettingsTab? = nil) {
        if window == nil { makeWindow() }
        if let tab {
            navigation.select(tab, recordHistory: false)
            navigation.searchQuery = ""
        }
        guard let window else { return }
        clampWindowFrame(window)
        lockSidebar(in: window)
        window.title = navigation.selectedTab.title
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        DispatchQueue.main.async { [weak self, weak window] in
            guard let window else { return }
            self?.lockSidebar(in: window)
            window.makeFirstResponder(nil)
        }
    }

    private func makeWindow() {
        let root = SettingsRootView(navigation: navigation, settings: settings)
        let hosting = NSHostingController(rootView: root)
        hosting.sizingOptions = []

        // Hosting SwiftUI NavigationSplitView + .toolbar inside NSHostingController as
        // contentViewController enables authentic macOS Tahoe window chrome: inset traffic
        // lights, floating Liquid Glass sidebar, and native Liquid Glass toolbar pills.
        let window = SettingsWindow(contentViewController: hosting)
        window.delegate = self
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.toolbarStyle = .unified
        window.titleVisibility = .visible
        window.title = navigation.selectedTab.title
        window.setContentSize(Self.defaultSize)
        window.contentMinSize = Self.minWindowSize
        window.contentMaxSize = Self.maxWindowSize
        window.minSize = Self.minWindowSize
        window.maxSize = Self.maxWindowSize
        window.collectionBehavior = [.fullScreenNone, .fullScreenDisallowsTiling]
        window.standardWindowButton(.zoomButton)?.isEnabled = false
        window.isReleasedWhenClosed = false

        if !window.setFrameUsingName("SettingsUIWindowV1") {
            window.center()
        }
        clampWindowFrame(window)
        window.setFrameAutosaveName("SettingsUIWindowV1")
        self.window = window
    }

    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        NSSize(
            width: min(max(frameSize.width, Self.minWindowSize.width), Self.maxWindowSize.width),
            height: min(max(frameSize.height, Self.minWindowSize.height), Self.maxWindowSize.height)
        )
    }

    func windowDidResize(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        lockSidebar(in: window)
    }

    private func clampWindowFrame(_ window: NSWindow) {
        var frame = window.frame
        let clampedW = min(max(frame.width, Self.minWindowSize.width), Self.maxWindowSize.width)
        let clampedH = min(max(frame.height, Self.minWindowSize.height), Self.maxWindowSize.height)
        if abs(clampedW - frame.width) > 0.5 || abs(clampedH - frame.height) > 0.5 {
            let oldTop = frame.maxY
            frame.size = NSSize(width: clampedW, height: clampedH)
            frame.origin.y = oldTop - clampedH
            window.setFrame(frame, display: false)
        }
    }

    /// Locks the underlying AppKit `NSSplitViewController` so the sidebar cannot collapse
    /// via divider drags, window resizing, or menu commands.
    private func lockSidebar(in window: NSWindow) {
        guard let rootVC = window.contentViewController else { return }
        func visit(_ vc: NSViewController) {
            if let splitVC = vc as? NSSplitViewController, let sidebarItem = splitVC.splitViewItems.first {
                sidebarItem.canCollapse = false
                sidebarItem.canCollapseFromWindowResize = false
                sidebarItem.minimumThickness = 212
                sidebarItem.maximumThickness = 248
                if sidebarItem.isCollapsed {
                    sidebarItem.isCollapsed = false
                }
                if splitVC.splitViewItems.count > 1 {
                    splitVC.splitViewItems[1].minimumThickness = 500
                }
            }
            for child in vc.children {
                visit(child)
            }
        }
        visit(rootVC)
    }
}

// MARK: - Split View Shell

private struct SettingsRootView: View {
    @Bindable var navigation: SettingsNavigationModel
    @Bindable var settings: DemoSettings

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            sidebar
                .frame(minWidth: 212)
                .navigationSplitViewColumnWidth(min: 212, ideal: 218, max: 248)
                .toolbar(removing: .sidebarToggle)
        } detail: {
            detailContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle(navigation.selectedTab.title)
                .toolbar {
                    ToolbarItemGroup(placement: .navigation) {
                        Button {
                            navigation.goBack()
                        } label: {
                            Image(systemName: "chevron.left")
                        }
                        .disabled(!navigation.canGoBack)
                        .accessibilityLabel(Text("Back"))

                        Button {
                            navigation.goForward()
                        } label: {
                            Image(systemName: "chevron.right")
                        }
                        .disabled(!navigation.canGoForward)
                        .accessibilityLabel(Text("Forward"))
                    }
                }
        }
        .navigationSplitViewStyle(.balanced)
        .frame(
            minWidth: SettingsWindowController.minWindowSize.width,
            maxWidth: SettingsWindowController.maxWindowSize.width,
            minHeight: SettingsWindowController.minWindowSize.height,
            maxHeight: SettingsWindowController.maxWindowSize.height
        )
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        let query = navigation.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let matchedTabs: [(tab: SettingsTab, subtitle: String?)] = SettingsTab.allCases.compactMap { tab in
            if query.isEmpty { return (tab, nil) }
            guard let subtitle = tab.matchedSubtitle(for: query) else { return nil }
            return (tab, subtitle.isEmpty ? nil : subtitle)
        }
        let groupedTabs: [[(tab: SettingsTab, subtitle: String?)]] = Dictionary(
            grouping: matchedTabs,
            by: { $0.tab.sidebarGroup }
        )
        .sorted { $0.key < $1.key }
        .map(\.value)

        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                TextField("Search Settings", text: $navigation.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                if !navigation.searchQuery.isEmpty {
                    Button {
                        navigation.searchQuery = ""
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
            .padding(.top, 4)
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
                                SidebarTabRow(
                                    tab: entry.tab,
                                    subtitle: entry.subtitle,
                                    isSelected: navigation.selectedTab == entry.tab
                                ) {
                                    navigation.select(entry.tab)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 14)
                }
            }
        }
    }

    // MARK: - Detail Pages

    @ViewBuilder
    private var detailContent: some View {
        switch navigation.selectedTab {
        case .general:
            GeneralSettingsView(settings: settings)
        case .appearance:
            AppearanceSettingsView(settings: settings)
        case .shortcuts:
            ShortcutsSettingsView()
        case .storage:
            StorageSettingsView(settings: settings)
        case .privacy:
            PrivacySettingsView(settings: settings)
        case .about:
            AboutSettingsView()
        }
    }
}

private struct SidebarTabRow: View {
    let tab: SettingsTab
    let subtitle: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                SettingsBadgeIcon(
                    symbolName: tab.symbolName,
                    topColor: tab.badgeColors.top,
                    bottomColor: tab.badgeColors.bottom,
                    symbolSize: 11.5
                )

                VStack(alignment: .leading, spacing: 1) {
                    Text(tab.title)
                        .font(.system(size: 13, weight: isSelected ? .medium : .regular))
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
                    .fill(isSelected ? Color.primary.opacity(0.085) : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private final class SettingsWindow: NSWindow {
    override var minSize: NSSize {
        get { SettingsWindowController.minWindowSize }
        set { super.minSize = SettingsWindowController.minWindowSize }
    }

    override var maxSize: NSSize {
        get { SettingsWindowController.maxWindowSize }
        set { super.maxSize = SettingsWindowController.maxWindowSize }
    }

    override var contentMinSize: NSSize {
        get { SettingsWindowController.minWindowSize }
        set { super.contentMinSize = SettingsWindowController.minWindowSize }
    }

    override var contentMaxSize: NSSize {
        get { SettingsWindowController.maxWindowSize }
        set { super.contentMaxSize = SettingsWindowController.maxWindowSize }
    }

    override func toggleFullScreen(_ sender: Any?) {}
    override func zoom(_ sender: Any?) {}
    override func performZoom(_ sender: Any?) {}

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // Yield key equivalents while a shortcut recorder is actively capturing keys.
        if ShortcutRecorderControl.activeRecorder != nil {
            return false
        }
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if modifiers == .command, event.keyCode == UInt16(kVK_ANSI_W) {
            performClose(nil)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}
