---
name: macos-settings-ui
description: Build macOS 27 (Tahoe) settings windows in SwiftUI and AppKit using the SettingsUI shell, Liquid Glass controls, motion constants, and AppKit shortcut recorder.
---

# macOS Settings UI

Reference source: `SettingsUI/`. Copy components from `SettingsUI/Shell/` and `SettingsUI/Controls/` directly; do not substitute stock SwiftUI controls.

## Window and Navigation

- Host `NavigationSplitView(columnVisibility: .constant(.all))` in `NSHostingController` with `sizingOptions = []` as `NSWindow.contentViewController`.
- `NSWindow`: `styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]`, `toolbarStyle = .unified`, `titleVisibility = .visible`.
- Bounds: `780x560` default, `720x480` min, `960x760` max. Disable zoom button and full-screen (`[.fullScreenNone, .fullScreenDisallowsTiling]`).
- Sidebar lock: walk `contentViewController` children on show and resize to configure `NSSplitViewController`: `canCollapse = false`, `canCollapseFromWindowResize = false`, sidebar thickness `212` min / `218` ideal / `248` max, detail min `500`. Remove `.sidebarToggle` from toolbar.
- Toolbar history: back/forward (`chevron.left`, `chevron.right`) in `ToolbarItemGroup(placement: .navigation)` backed by a history stack.
- Sidebar search: `28pt` capsule (`Color.primary.opacity(0.065)`) at top of sidebar. Match tab titles and setting labels; render matched setting labels as a `10.5pt` secondary subtitle.
- Sidebar rows: `12pt` spacers between groups, `2pt` spacing within groups. Each row has a `22x22` (`r = 6`) vertical-gradient SF Symbol badge (`SettingsBadgeIcon`, `11.5pt` semibold white glyph), `13pt` label, and `Color.primary.opacity(0.085)` (`r = 8`) selection fill.

## Form and Rows

- Wrap each page in `PreferencesForm` (`.formStyle(.grouped)`, `.contentMargins(.top, 0, for: .scrollContent)`, `DisableScrollBounce`).
- Use `SettingsRowTitle`: `13pt` primary title, optional `11.5pt` secondary description, `2.5pt` spacing.
- Descriptions: at most one line; omit when the label is self-explanatory.
- Dependent disabled rows: `.disabled(!enabled).opacity(enabled ? 1 : 0.5)`.
- One control per setting; no decorative duplicates.

## Controls and Motion

- Spring: `Animation.spring(response: 0.26, dampingFraction: 0.86)`. Pass `nil` when `accessibilityReduceMotion` is true.
- `LiquidGlassSegmentedPicker` (never `.pickerStyle(.segmented)`): `1.21x` pressed width, `39pt` pressed height, `1.095x` dual-masked center magnification, monotonic drag center map, width interpolation across adjacent segments, `.alignment` haptic per crossing.
- `GlassTrackSlider`: `4pt` track, `.glassEffect(.regular -> .clear)` capsule knob (`24x15` resting, `36x26` dragging).
- `MagneticDetentSlider`: `GlassTrackSlider` with center detent `0.5`, snap radius `0.048`, `.alignment` haptic on entry.
- `GlassStepSlider`: free drag with stop ticks and `.alignment` haptics; commit only on release so cancelling a `.confirmationDialog` springs the knob back to the active value.
- `AppearanceSchemeCard`: `82x56` (`r = 8`) wallpaper and miniature window preview, diagonal split mask for `Follow System`, `2.5pt` `Color.accentColor` ring (`r = 11`).
- `StorageBreakdownView`: `8pt` capsule bar, `6pt` min sliver, `1.5pt` inter-segment gap, `monospacedDigit` summary and legend.
- `ArrowCursorOverlay`: overlay on custom SwiftUI controls containing `Text` to prevent AppKit I-beam cursors.

## Shortcuts and Keyboard

- Use `AppShortcut`, `GlobalHotkeyManager` (Carbon `RegisterEventHotKey`), `ShortcutRecorderControl`, and `ShortcutSettingRow`.
- `ShortcutRecorderControl`: `136x26` AppKit pill (`r = 13`, continuous), `1.5pt` accent focus border, live modifier preview, `Escape` cancels, clears conflicting bindings.
- `ShortcutSettingRow`: hover-revealed `22x22` circular reset button when customized (`scaleEffect(0.86 -> 1)`, `opacity(0 -> 1)`, `.easeOut(duration: 0.14)`).
- `NSWindow.performKeyEquivalent`: check `ShortcutRecorderControl.activeRecorder != nil` before handling `⌘W` so recording does not close the window.
- Pause `GlobalHotkeyManager` while any recorder is active; resume on commit, cancel, or `NSWindow.didResignKeyNotification`.
- Global shortcuts require a primary modifier (non-Shift) or function key and reject bare `⌘Q`, `⌘W`, `⌘H`, `⌘M`, `⌘,`. Local shortcuts also allow `Space`, `Tab`, `⌫`, `⌦`.

## AI-Agent-Native Blueprint Studio Workflow

Instead of describing settings layouts back-and-forth in prose, use the structured Blueprint IR (`settings-ui.json`, schema at `schema/settings-blueprint.schema.json`) and `tools/settings-studio`:

1. **Draft a blueprint first** from the user's existing app state (`tools/settings-studio init settings-ui.json --template standard` or write JSON directly following `schema/settings-blueprint.schema.json`), pre-populating `bindingKey` and `agentNote` fields.
2. **Validate** with `tools/settings-studio validate settings-ui.json`.
3. **Let the human drag & polish visually (0-code)** by launching native macOS Studio:
   - CLI (blocks until the user clicks **Send to Agent** and prints structured diff + updated JSON):
     `./tools/settings-studio design ./settings-ui.json`
   - MCP Server (`./tools/settings-studio mcp`): exposes `list_settings_controls`, `create_blueprint_template`, `validate_settings_blueprint`, `design_settings_ui`, and `scaffold_settings_swift`.
4. **Scaffold deterministic Swift 6.4 code**:
   `./tools/settings-studio scaffold ./settings-ui.json --out ./Sources/Settings --include-kit`
   Generates `SettingsTab.swift` (with exact RGB badge gradients and auto-indexed `searchableTerms`), `SettingsState.swift`, `SettingsWindowController.swift`, `Pages/*.swift`, and bundles `SettingsUI/Controls/`.
5. **Wire real app logic**: Replace the generated `// TODO(agent): ...` comments and `bindingKey` properties with the target app's actual `@Observable` store, `UserDefaults`, Sparkle updater, or `SMAppService`.

## Source Map

| Component | File |
| --- | --- |
| Window, split lock, toolbar history, sidebar search | `SettingsUI/Shell/SettingsWindowController.swift` |
| Tabs, sidebar groups, badge gradients, search terms | `SettingsUI/Shell/SettingsTab.swift` |
| `PreferencesForm`, `DisableScrollBounce`, row views, `SettingsBadgeIcon`, `ArrowCursorOverlay` | `SettingsUI/Controls/SettingsForm.swift` |
| `LiquidGlassSegmentedPicker` | `SettingsUI/Controls/LiquidGlassSegmentedPicker.swift` |
| `GlassTrackSlider`, `MagneticDetentSlider`, `GlassStepSlider` | `SettingsUI/Controls/LiquidGlassSliders.swift` |
| `AppearanceSchemeCard` | `SettingsUI/Controls/AppearanceSchemeCard.swift` |
| `StorageBreakdownView` | `SettingsUI/Controls/StorageBreakdownView.swift` |
| `AppShortcut`, `GlobalHotkeyManager`, `ShortcutRecorderControl`, `ShortcutSettingRow` | `SettingsUI/Controls/ShortcutRecorder.swift` |
| Blueprint Studio (visual drag-and-drop designer + live renderer) | `SettingsUI/Studio/` |
| Blueprint JSON Schema | `schema/settings-blueprint.schema.json` |
| Agent CLI, validator, Swift scaffolder, and stdio MCP server | `tools/settings-studio` |
| Menu bar | `SettingsUI/App/ApplicationMenu.swift` |
