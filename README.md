# SettingsUI

Reference implementation of a native macOS 27 (Tahoe) settings window in SwiftUI and AppKit, with zero third-party dependencies.

Each control style, motion curve, window chrome detail, and keyboard interaction appears once in a runnable application so humans and coding agents can inspect and reuse the exact implementation without guesswork.

![SettingsUI](docs/hero.png)

## Requirements

- macOS 27.0 or later
- Xcode 27.0 or later (Swift 6.4)

## Build and Install

```sh
./install.sh
```

`install.sh` invokes `scripts/install.sh`, which resolves the product path from Xcode's default `DerivedData` via `scripts/xcode-path.py`, builds the `Release` configuration, verifies the code signature before and after staging, installs atomically into `/Applications/SettingsUI.app`, and opens the app.

To build without installing:

```sh
xcodebuild -project SettingsUI.xcodeproj -scheme SettingsUI -configuration Release build
```

If `project.yml` is edited, regenerate `SettingsUI.xcodeproj` with `xcodegen generate`.

## Layout

```text
SettingsUI/
├── App/
│   ├── SettingsUIApp.swift              NSApplication entry point and global hotkey wiring
│   └── ApplicationMenu.swift            Standard App/File/Edit/Window/Help menu bar
├── Shell/
│   ├── SettingsWindowController.swift   NSWindow chrome, NSSplitViewController lock, history toolbar, sidebar search
│   └── SettingsTab.swift                Tab definitions, sidebar groups, badge gradients, search terms
├── Controls/
│   ├── SettingsForm.swift               PreferencesForm, DisableScrollBounce, row primitives, SettingsBadgeIcon, ArrowCursorOverlay
│   ├── LiquidGlassSegmentedPicker.swift Draggable magnifying lens segmented control
│   ├── LiquidGlassSliders.swift         GlassTrackSlider, MagneticDetentSlider, GlassStepSlider
│   ├── AppearanceSchemeCard.swift       Follow System / Light / Dark miniature window cards
│   ├── StorageBreakdownView.swift       Segmented capsule usage bar with minimum-sliver clamping
│   └── ShortcutRecorder.swift           AppShortcut, Carbon GlobalHotkeyManager, AppKit recorder pill, hover reset row
├── State/
│   ├── DemoSettings.swift               @Observable local state and interactive update state machine
│   └── AppIconCache.swift               LaunchServices app URL and downsampled NSImage cache
└── Pages/
    ├── GeneralSettingsView.swift        Update banner + options sheet, toggle variants, segmented picker
    ├── AppearanceSettingsView.swift     Appearance cards, magnetic detent slider, badge-icon toggle
    ├── ShortcutsSettingsView.swift      Global and local shortcut recorder rows
    ├── StorageSettingsView.swift        Storage bar, step slider with confirmation rollback, 3-state action row
    ├── PrivacySettingsView.swift        Header/footer section, app exclusion list, NSOpenPanel picker
    └── AboutSettingsView.swift          App identity header and external link row
```

## Specification

### Window and Split View

| Property | Value |
| --- | --- |
| Default size | `780 x 560` |
| Minimum size | `720 x 480` |
| Maximum size | `960 x 760` |
| Sidebar thickness | `212` min, `218` ideal, `248` max (`canCollapse = false`) |
| Detail minimum thickness | `500` |
| Window chrome | `NSHostingController` (`sizingOptions = []`), `.fullSizeContentView`, `.unified` toolbar, zoom and fullscreen disabled |
| Sidebar search field | `28pt` capsule, `Color.primary.opacity(0.065)`, matches tab titles and setting labels |
| Sidebar badges | `22 x 22`, `cornerRadius = 6`, vertical linear gradient, white SF Symbol (`11.5pt` semibold) |
| Sidebar row selection | `cornerRadius = 8`, `Color.primary.opacity(0.085)` |

### Controls and Motion

| Component | Parameters |
| --- | --- |
| Shared spring | `Animation.spring(response: 0.26, dampingFraction: 0.86)` (`nil` when `accessibilityReduceMotion` is enabled) |
| `LiquidGlassSegmentedPicker` | `1.21x` pressed width, `39pt` pressed height, `1.095x` dual-masked zoom, monotonic drag center map, width interpolation across adjacent segments, `.alignment` haptic per stop |
| `GlassTrackSlider` | `4pt` track, `.glassEffect(.regular -> .clear)` capsule knob (`24 x 15` resting, `36 x 26` dragging) |
| `MagneticDetentSlider` | Center detent at `0.5`, snap radius `0.048`, `.alignment` haptic on entry |
| `GlassStepSlider` | Free drag with stop ticks and `.alignment` haptics, deferred commit on release for confirmation dialogs |
| `AppearanceSchemeCard` | `82 x 56` preview (`r = 8`), `2.5pt` `Color.accentColor` ring (`r = 11`), diagonal split mask for `Follow System` |
| `StorageBreakdownView` | `8pt` capsule bar, `6pt` minimum sliver, `1.5pt` inter-segment gap, `monospacedDigit` summary |
| `ShortcutRecorderControl` | `136 x 26` AppKit pill (`r = 13`, continuous curve), `1.5pt` accent focus border, live modifier preview, `Escape` cancels, clears conflicting bindings |
| `ShortcutSettingRow` reset | `22 x 22` circle, `scaleEffect(0.86 -> 1)`, `opacity(0 -> 1)`, `.easeOut(duration: 0.14)` on row hover when customized |

### Keyboard Invariants

- `NSWindow.performKeyEquivalent` checks `ShortcutRecorderControl.activeRecorder != nil` before handling `⌘W` so recording never closes the window.
- `GlobalHotkeyManager` pauses Carbon `RegisterEventHotKey` while any recorder is active and resumes on commit, cancel, or window resign.
- Global shortcuts require a primary modifier or function key and reject bare `⌘Q`, `⌘W`, `⌘H`, `⌘M`, `⌘,`. Local shortcuts additionally accept `Space`, `Tab`, `⌫`, and `⌦`.

## Agent Skill

A concise agent skill is bundled at `skills/macos-settings-ui/SKILL.md`.

Install it for local coding agents:

```sh
cp -R skills/macos-settings-ui ~/.agents/skills/
```

Summary of the rules enforced by the skill:

- Host `NavigationSplitView` inside `NSHostingController` (`sizingOptions = []`) with locked `NSSplitViewController` sidebar bounds (`212...248`) and toolbar history pills.
- Use `PreferencesForm` (grouped style, `DisableScrollBounce`) and `SettingsRowTitle` (`13pt` / `11.5pt`); keep descriptions to a single factual line or omit them.
- Reuse `LiquidGlassSegmentedPicker`, `MagneticDetentSlider`, `GlassStepSlider`, `AppearanceSchemeCard`, `StorageBreakdownView`, and `ShortcutRecorderControl` directly rather than stock SwiftUI replacements.
- Preserve `glassSpring` (`response: 0.26, dampingFraction: 0.86`), `.alignment` haptics, `ArrowCursorOverlay`, and `accessibilityReduceMotion` fallbacks.
- Yield `⌘W` and pause Carbon global hotkeys while a shortcut recorder is active.

## License

MIT
