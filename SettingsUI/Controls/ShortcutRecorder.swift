import AppKit
import Carbon.HIToolbox
import SwiftUI
import Synchronization

extension Notification.Name {
    static let appShortcutDidChange = Self("SettingsUI.shortcutDidChange")
}

// MARK: - Native AppShortcut Value Type

struct AppShortcut: Codable, Hashable, Sendable {
    static let supportedModifiers: NSEvent.ModifierFlags = [.command, .option, .control, .shift]

    let keyCode: UInt32
    let modifiers: UInt32

    init(keyCode: Int, modifiers: NSEvent.ModifierFlags) {
        self.keyCode = UInt32(keyCode)
        self.modifiers = UInt32(modifiers.intersection(Self.supportedModifiers).rawValue)
    }

    init?(event: NSEvent) {
        let code = Int(event.keyCode)
        guard !Self.modifierOnlyKeyCodes.contains(code) else { return nil }
        let mods = event.modifierFlags.intersection(Self.supportedModifiers)
        self.keyCode = UInt32(code)
        self.modifiers = UInt32(mods.rawValue)
    }

    var modifierFlags: NSEvent.ModifierFlags {
        NSEvent.ModifierFlags(rawValue: UInt(modifiers)).intersection(Self.supportedModifiers)
    }

    var carbonModifiers: UInt32 {
        var result: UInt32 = 0
        let flags = modifierFlags
        if flags.contains(.command) { result |= UInt32(cmdKey) }
        if flags.contains(.option) { result |= UInt32(optionKey) }
        if flags.contains(.control) { result |= UInt32(controlKey) }
        if flags.contains(.shift) { result |= UInt32(shiftKey) }
        return result
    }

    var displayString: String {
        Self.modifierSymbols(for: modifierFlags) + Self.keyDisplayName(for: Int(keyCode))
    }

    static func modifierSymbols(for flags: NSEvent.ModifierFlags) -> String {
        var out = ""
        if flags.contains(.control) { out += "⌃" }
        if flags.contains(.option) { out += "⌥" }
        if flags.contains(.shift) { out += "⇧" }
        if flags.contains(.command) { out += "⌘" }
        return out
    }

    static func isFunctionKey(keyCode: Int) -> Bool {
        functionKeyNames[keyCode] != nil
    }

    /// Single keys (optionally with Shift) safe to bind for local actions without a primary modifier.
    static func isLocalSingleKey(keyCode: Int) -> Bool {
        switch keyCode {
        case kVK_Space, kVK_Tab, kVK_Delete, kVK_ForwardDelete:
            return true
        default:
            return false
        }
    }

    private static let modifierOnlyKeyCodes: Set<Int> = [
        kVK_Command, kVK_RightCommand,
        kVK_Shift, kVK_RightShift,
        kVK_Option, kVK_RightOption,
        kVK_Control, kVK_RightControl,
        kVK_CapsLock, kVK_Function,
    ]

    private static let functionKeyNames: [Int: String] = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4",
        kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8",
        kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15", kVK_F16: "F16",
        kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
    ]

    private static let specialKeyNames: [Int: String] = [
        kVK_Space: "Space",
        kVK_Return: "↵",
        kVK_ANSI_KeypadEnter: "⌤",
        kVK_Tab: "⇥",
        kVK_Delete: "⌫",
        kVK_ForwardDelete: "⌦",
        kVK_Escape: "⎋",
        kVK_LeftArrow: "←",
        kVK_RightArrow: "→",
        kVK_UpArrow: "↑",
        kVK_DownArrow: "↓",
        kVK_Home: "↖",
        kVK_End: "↘",
        kVK_PageUp: "⇞",
        kVK_PageDown: "⇟",
        kVK_ANSI_A: "A", kVK_ANSI_B: "B", kVK_ANSI_C: "C", kVK_ANSI_D: "D",
        kVK_ANSI_E: "E", kVK_ANSI_F: "F", kVK_ANSI_G: "G", kVK_ANSI_H: "H",
        kVK_ANSI_I: "I", kVK_ANSI_J: "J", kVK_ANSI_K: "K", kVK_ANSI_L: "L",
        kVK_ANSI_M: "M", kVK_ANSI_N: "N", kVK_ANSI_O: "O", kVK_ANSI_P: "P",
        kVK_ANSI_Q: "Q", kVK_ANSI_R: "R", kVK_ANSI_S: "S", kVK_ANSI_T: "T",
        kVK_ANSI_U: "U", kVK_ANSI_V: "V", kVK_ANSI_W: "W", kVK_ANSI_X: "X",
        kVK_ANSI_Y: "Y", kVK_ANSI_Z: "Z",
        kVK_ANSI_0: "0", kVK_ANSI_1: "1", kVK_ANSI_2: "2", kVK_ANSI_3: "3",
        kVK_ANSI_4: "4", kVK_ANSI_5: "5", kVK_ANSI_6: "6", kVK_ANSI_7: "7",
        kVK_ANSI_8: "8", kVK_ANSI_9: "9",
        kVK_ANSI_Minus: "-", kVK_ANSI_Equal: "=",
        kVK_ANSI_LeftBracket: "[", kVK_ANSI_RightBracket: "]",
        kVK_ANSI_Backslash: "\\", kVK_ANSI_Semicolon: ";",
        kVK_ANSI_Quote: "'", kVK_ANSI_Comma: ",",
        kVK_ANSI_Period: ".", kVK_ANSI_Slash: "/",
        kVK_ANSI_Grave: "`",
    ]

    static func keyDisplayName(for keyCode: Int) -> String {
        if let name = functionKeyNames[keyCode] ?? specialKeyNames[keyCode] {
            return name
        }
        return translatedKeyCharacter(for: keyCode)?.uppercased() ?? "Key \(keyCode)"
    }

    private static func translatedKeyCharacter(for keyCode: Int) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
            let rawLayout = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let layoutData = unsafeBitCast(rawLayout, to: CFData.self)
        guard let bytePtr = CFDataGetBytePtr(layoutData) else { return nil }
        let layoutPtr = bytePtr.withMemoryRebound(to: UCKeyboardLayout.self, capacity: 1) { $0 }
        var deadKeyState: UInt32 = 0
        var chars = [UniChar](repeating: 0, count: 4)
        var length = 0
        let status = UCKeyTranslate(
            layoutPtr, UInt16(keyCode), UInt16(kUCKeyActionDisplay),
            0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysBit),
            &deadKeyState, chars.count, &length, &chars
        )
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: chars, count: length)
    }
}

// MARK: - Carbon Global Hotkey Manager

@MainActor
final class GlobalHotkeyManager {
    static let shared = GlobalHotkeyManager()

    private static let hotKeySignature: OSType = 0x5354_5549 // 'STUI'
    private static let hotKeyIDValue: UInt32 = 1

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRef: EventHotKeyRef?
    private var registeredShortcut: AppShortcut?
    private var handler: (@MainActor () -> Void)?
    private var pauseDepth = 0

    private init() {}

    func start(shortcut: AppShortcut?, onTrigger: @escaping @MainActor () -> Void) {
        handler = onTrigger
        registeredShortcut = shortcut
        installEventHandlerIfNeeded()
        applyRegistration()
    }

    func updateShortcut(_ shortcut: AppShortcut?) {
        registeredShortcut = shortcut
        applyRegistration()
    }

    func pause() {
        pauseDepth += 1
        if pauseDepth == 1 {
            unregisterCurrentHotKey()
        }
    }

    func resume() {
        guard pauseDepth > 0 else { return }
        pauseDepth -= 1
        if pauseDepth == 0 {
            applyRegistration()
        }
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandlerRef == nil else { return }
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let callback: EventHandlerUPP = { _, event, _ -> OSStatus in
            guard let event else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let err = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard err == noErr,
                hotKeyID.signature == GlobalHotkeyManager.hotKeySignature,
                hotKeyID.id == GlobalHotkeyManager.hotKeyIDValue
            else { return OSStatus(eventNotHandledErr) }

            MainActor.assumeIsolated {
                GlobalHotkeyManager.shared.handleHotKeyPressed()
            }
            return noErr
        }
        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventSpec,
            nil,
            &eventHandlerRef
        )
    }

    private func handleHotKeyPressed() {
        guard pauseDepth == 0 else { return }
        handler?()
    }

    private func applyRegistration() {
        unregisterCurrentHotKey()
        guard pauseDepth == 0, let shortcut = registeredShortcut else { return }
        let hotKeyID = EventHotKeyID(signature: Self.hotKeySignature, id: Self.hotKeyIDValue)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if status == noErr {
            hotKeyRef = ref
        }
    }

    private func unregisterCurrentHotKey() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
    }
}

// MARK: - Shortcut Registry

enum AppShortcutSlot: String, CaseIterable, Identifiable {
    case showWindow
    case quickAction

    var id: String { rawValue }
    var isGlobal: Bool { self == .showWindow }

    static let reservedLocalShortcuts: Set<AppShortcut> = [
        AppShortcut(keyCode: kVK_ANSI_Z, modifiers: [.command]),
        AppShortcut(keyCode: kVK_ANSI_Comma, modifiers: [.command]),
        AppShortcut(keyCode: kVK_ANSI_Q, modifiers: [.command]),
        AppShortcut(keyCode: kVK_ANSI_W, modifiers: [.command]),
        AppShortcut(keyCode: kVK_ANSI_C, modifiers: [.command]),
        AppShortcut(keyCode: kVK_ANSI_X, modifiers: [.command]),
        AppShortcut(keyCode: kVK_ANSI_V, modifiers: [.command]),
        AppShortcut(keyCode: kVK_ANSI_A, modifiers: [.command]),
    ]

    var storageKey: String { "SettingsUIShortcut_\(rawValue)" }

    var defaultShortcut: AppShortcut? {
        switch self {
        case .showWindow: AppShortcut(keyCode: kVK_Space, modifiers: [.option])
        case .quickAction: AppShortcut(keyCode: kVK_ANSI_K, modifiers: [.command])
        }
    }

    private struct CacheKey: Hashable {
        let defaultsID: ObjectIdentifier
        let slot: AppShortcutSlot
    }

    private static let cache = Mutex<[CacheKey: AppShortcut?]>([:])

    var shortcut: AppShortcut? { shortcut(from: .standard) }

    func shortcut(from defaults: UserDefaults) -> AppShortcut? {
        let key = CacheKey(defaultsID: ObjectIdentifier(defaults), slot: self)
        if let hit = Self.cache.withLock({ $0[key] }) {
            return hit
        }
        let resolved: AppShortcut?
        if let stored = defaults.object(forKey: storageKey) {
            if let data = stored as? Data,
                let decoded = try? JSONDecoder().decode(AppShortcut.self, from: data)
            {
                resolved = decoded
            } else {
                resolved = nil
            }
        } else {
            resolved = defaultShortcut
        }
        Self.cache.withLock { $0[key] = resolved }
        return resolved
    }

    @MainActor
    func setShortcut(_ shortcut: AppShortcut?, in defaults: UserDefaults = .standard) {
        if let shortcut {
            for other in Self.allCases where other != self && other.shortcut(from: defaults) == shortcut {
                other.storeRaw(nil, in: defaults)
            }
            storeRaw(shortcut, in: defaults)
        } else {
            storeRaw(nil, in: defaults)
        }
    }

    @MainActor
    private func storeRaw(_ shortcut: AppShortcut?, in defaults: UserDefaults) {
        if let shortcut {
            guard let data = try? JSONEncoder().encode(shortcut) else { return }
            defaults.set(data, forKey: storageKey)
        } else if defaultShortcut != nil {
            defaults.set(false, forKey: storageKey)
        } else {
            defaults.removeObject(forKey: storageKey)
        }
        Self.cache.withLock {
            $0[CacheKey(defaultsID: ObjectIdentifier(defaults), slot: self)] = shortcut
        }
        if isGlobal && defaults === UserDefaults.standard {
            GlobalHotkeyManager.shared.updateShortcut(shortcut)
        }
        NotificationCenter.default.post(
            name: .appShortcutDidChange,
            object: nil,
            userInfo: ["slot": self]
        )
    }

    var isDefault: Bool { shortcut == defaultShortcut }

    @MainActor
    func resetToDefault(in defaults: UserDefaults = .standard) {
        if let defaultShortcut {
            for other in Self.allCases where other != self && other.shortcut(from: defaults) == defaultShortcut {
                other.storeRaw(nil, in: defaults)
            }
        }
        defaults.removeObject(forKey: storageKey)
        Self.cache.withLock {
            $0[CacheKey(defaultsID: ObjectIdentifier(defaults), slot: self)] = defaultShortcut
        }
        if isGlobal && defaults === UserDefaults.standard {
            GlobalHotkeyManager.shared.updateShortcut(defaultShortcut)
        }
        NotificationCenter.default.post(
            name: .appShortcutDidChange,
            object: nil,
            userInfo: ["slot": self]
        )
    }

    static func isAllowed(_ candidate: AppShortcut, for target: AppShortcutSlot) -> Bool {
        if target.isGlobal {
            let forbiddenGlobal: Set<AppShortcut> = [
                AppShortcut(keyCode: kVK_ANSI_Q, modifiers: [.command]),
                AppShortcut(keyCode: kVK_ANSI_W, modifiers: [.command]),
                AppShortcut(keyCode: kVK_ANSI_H, modifiers: [.command]),
                AppShortcut(keyCode: kVK_ANSI_M, modifiers: [.command]),
                AppShortcut(keyCode: kVK_ANSI_Comma, modifiers: [.command]),
            ]
            return !forbiddenGlobal.contains(candidate)
        }
        return !reservedLocalShortcuts.contains(candidate)
    }
}

// MARK: - AppKit Shortcut Recorder Pill

@MainActor
final class ShortcutRecorderControl: NSView {
    /// Tracks whichever recorder is actively capturing keys so window shortcuts (`⌘W`) yield to it.
    private(set) static weak var activeRecorder: ShortcutRecorderControl?

    var targetShortcut: AppShortcutSlot {
        didSet {
            guard targetShortcut != oldValue else { return }
            refreshUI()
        }
    }

    private let label = NSTextField(labelWithString: "")
    private let clearButton = NSButton()
    private var isRecording = false
    private var isHovered = false
    private var liveModifiers: NSEvent.ModifierFlags = []
    private var eventMonitor: Any?
    private var changeObserver: NSObjectProtocol?
    private var windowResignObserver: NSObjectProtocol?
    private var trackingArea: NSTrackingArea?

    override var acceptsFirstResponder: Bool { true }
    override var intrinsicContentSize: NSSize { NSSize(width: 136, height: 26) }

    init(shortcut: AppShortcutSlot) {
        self.targetShortcut = shortcut
        super.init(frame: NSRect(x: 0, y: 0, width: 136, height: 26))
        wantsLayer = true
        setupViews()
        refreshUI()

        changeObserver = NotificationCenter.default.addObserver(
            forName: .appShortcutDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshUI() }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    isolated deinit {
        stopRecording()
        if let changeObserver { NotificationCenter.default.removeObserver(changeObserver) }
        if let windowResignObserver { NotificationCenter.default.removeObserver(windowResignObserver) }
    }

    private func setupViews() {
        label.font = .systemFont(ofSize: 12.5, weight: .medium)
        label.alignment = .center
        label.lineBreakMode = .byTruncatingTail
        label.translatesAutoresizingMaskIntoConstraints = false

        let clearImage = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: "Clear Shortcut")?
            .withSymbolConfiguration(.init(pointSize: 11, weight: .regular))
        clearButton.image = clearImage
        clearButton.isBordered = false
        clearButton.bezelStyle = .inline
        clearButton.contentTintColor = .tertiaryLabelColor
        clearButton.target = self
        clearButton.action = #selector(clearShortcut)
        clearButton.translatesAutoresizingMaskIntoConstraints = false

        addSubview(label)
        addSubview(clearButton)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(greaterThanOrEqualToConstant: 128),
            heightAnchor.constraint(equalToConstant: 26),

            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -24),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),

            clearButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            clearButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            clearButton.widthAnchor.constraint(equalToConstant: 16),
            clearButton.heightAnchor.constraint(equalToConstant: 16),
        ])
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .arrow)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
        updateLayerStyle()
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        updateLayerStyle()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let windowResignObserver {
            NotificationCenter.default.removeObserver(windowResignObserver)
            self.windowResignObserver = nil
        }
        guard let window else {
            stopRecording()
            return
        }
        windowResignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: window, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.stopRecording() }
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateLayerStyle()
    }

    override func mouseDown(with event: NSEvent) {
        let local = convert(event.locationInWindow, from: nil)
        if !clearButton.isHidden, clearButton.frame.insetBy(dx: -3, dy: -3).contains(local) {
            clearShortcut()
            return
        }
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    @objc private func clearShortcut() {
        stopRecording()
        targetShortcut.setShortcut(nil)
        refreshUI()
    }

    private func startRecording() {
        if let other = Self.activeRecorder, other !== self {
            other.stopRecording()
        }
        guard let window else { return }
        window.makeFirstResponder(self)
        isRecording = true
        liveModifiers = []
        Self.activeRecorder = self
        GlobalHotkeyManager.shared.pause()

        if let eventMonitor { NSEvent.removeMonitor(eventMonitor) }
        eventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            let consumed = MainActor.assumeIsolated {
                self?.handleMonitoredEvent(event) ?? false
            }
            return consumed ? nil : event
        }
        refreshUI()
    }

    func stopRecording() {
        guard isRecording else { return }
        isRecording = false
        liveModifiers = []
        if Self.activeRecorder === self {
            Self.activeRecorder = nil
        }
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
            self.eventMonitor = nil
        }
        GlobalHotkeyManager.shared.resume()
        refreshUI()
    }

    private func handleMonitoredEvent(_ event: NSEvent) -> Bool {
        if event.type == .leftMouseDown || event.type == .rightMouseDown {
            let local = convert(event.locationInWindow, from: nil)
            if event.window !== self.window || !bounds.contains(local) {
                stopRecording()
            }
            return false
        }

        if event.type == .flagsChanged {
            liveModifiers = event.modifierFlags.intersection(AppShortcut.supportedModifiers)
            refreshUI()
            return true
        }

        guard event.type == .keyDown else { return false }

        let modifiers = event.modifierFlags.intersection(AppShortcut.supportedModifiers)
        let keyCode = Int(event.keyCode)

        if modifiers.isEmpty && keyCode == kVK_Escape {
            stopRecording()
            return true
        }

        let hasPrimaryModifier = !modifiers.subtracting([.shift]).isEmpty
        let allowedSingleKey = !targetShortcut.isGlobal && AppShortcut.isLocalSingleKey(keyCode: keyCode)
        guard (hasPrimaryModifier || AppShortcut.isFunctionKey(keyCode: keyCode) || allowedSingleKey),
            let candidate = AppShortcut(event: event)
        else {
            NSSound.beep()
            return true
        }

        guard AppShortcutSlot.isAllowed(candidate, for: targetShortcut) else {
            NSSound.beep()
            return true
        }

        targetShortcut.setShortcut(candidate)
        stopRecording()
        return true
    }

    private func refreshUI() {
        if isRecording {
            if liveModifiers.isEmpty {
                label.stringValue = "Press Shortcut"
                label.textColor = .controlAccentColor
            } else {
                label.stringValue = AppShortcut.modifierSymbols(for: liveModifiers) + "…"
                label.textColor = .labelColor
            }
            clearButton.isHidden = true
        } else if let bound = targetShortcut.shortcut {
            label.stringValue = bound.displayString
            label.textColor = .labelColor
            clearButton.isHidden = false
        } else {
            label.stringValue = "Record Shortcut"
            label.textColor = .tertiaryLabelColor
            clearButton.isHidden = true
        }
        updateLayerStyle()
    }

    private func updateLayerStyle() {
        guard let layer else { return }
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.cornerRadius = 13
        layer.cornerCurve = .continuous
        if isRecording {
            layer.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(isDark ? 0.18 : 0.10).cgColor
            layer.borderColor = NSColor.controlAccentColor.cgColor
            layer.borderWidth = 1.5
        } else {
            let fillAlpha: CGFloat = isHovered ? (isDark ? 0.14 : 0.085) : (isDark ? 0.10 : 0.055)
            layer.backgroundColor = (isDark ? NSColor.white : NSColor.black).withAlphaComponent(fillAlpha).cgColor
            layer.borderColor = (isDark ? NSColor.white : NSColor.black).withAlphaComponent(isDark ? 0.12 : 0.09).cgColor
            layer.borderWidth = 0.5
        }
        CATransaction.commit()
    }
}

private struct ShortcutRecorderView: NSViewRepresentable {
    let shortcut: AppShortcutSlot

    func makeNSView(context: Context) -> ShortcutRecorderControl {
        ShortcutRecorderControl(shortcut: shortcut)
    }

    func updateNSView(_ nsView: ShortcutRecorderControl, context: Context) {
        nsView.targetShortcut = shortcut
    }
}

// MARK: - Settings Row with Hover-Animated Reset Button

struct ShortcutSettingRow: View {
    let label: LocalizedStringKey
    let description: LocalizedStringKey?
    let shortcut: AppShortcutSlot

    @State private var isRowHovered = false
    @State private var isResetHovered = false
    @State private var isCustom: Bool

    init(label: LocalizedStringKey, description: LocalizedStringKey? = nil, shortcut: AppShortcutSlot) {
        self.label = label
        self.description = description
        self.shortcut = shortcut
        _isCustom = State(initialValue: !shortcut.isDefault)
    }

    private var showsResetButton: Bool { isCustom && isRowHovered }

    var body: some View {
        HStack(spacing: 12) {
            SettingsRowTitle(title: label, description: description)
            Spacer(minLength: 12)
            HStack(spacing: 8) {
                Button {
                    shortcut.resetToDefault()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(isResetHovered ? Color.primary : Color.secondary)
                        .frame(width: 22, height: 22)
                        .background(
                            Circle()
                                .fill(Color.primary.opacity(isResetHovered ? 0.11 : 0.06))
                        )
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .onHover { isResetHovered = $0 }
                .opacity(showsResetButton ? 1 : 0)
                .scaleEffect(showsResetButton ? 1 : 0.86)
                .allowsHitTesting(showsResetButton)
                .animation(.easeOut(duration: 0.14), value: showsResetButton)
                .help(Text("Reset to Default"))
                .accessibilityLabel(Text("Reset to Default"))

                ShortcutRecorderView(shortcut: shortcut)
                    .fixedSize()
            }
            .textSelection(.disabled)
        }
        .contentShape(Rectangle())
        .onHover { isRowHovered = $0 }
        .onReceive(NotificationCenter.default.publisher(for: .appShortcutDidChange)) { _ in
            isCustom = !shortcut.isDefault
        }
    }
}
