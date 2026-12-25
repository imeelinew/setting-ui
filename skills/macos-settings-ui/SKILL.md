---
name: macos-settings-ui
description: Implement native macOS Tahoe settings windows using the SettingsUI reference shell, Liquid Glass controls, motion parameters, and AppKit shortcut recorder. Use when building or refactoring a macOS preferences window in SwiftUI and AppKit.
---

# macOS Settings UI

Reference implementation: `SettingsUI/` in this repository. Copy components verbatim rather than reimplementing approximations with stock SwiftUI controls.

## Window and Navigation

- Host `NavigationSplitView(columnVisibility: .constant(.all))` inside `NSHostingController` with `sizingOptions = []` as the `NSWindow.contentViewController`.
- Set `styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]`, `toolbarStyle = .unified`, `titleVisibility = .visible`.
- Clamp window bounds: `780x560` default, `720x480` minimum, `960x760` maximum. Disable zoom and full-screen.
- Walk the `NSViewController` tree on show and resize to lock the underlying `NSSplitViewController`: `canCollapse = false`, `canCollapseFromWindowResize = false`, sidebar thickness `212...248`, detail minimum `500`. Remove `.sidebarToggle` from the toolbar.
- Put back/forward navigation (`chevron.left`, `chevron.right`) in `ToolbarItemGroup(placement: .navigation)` backed by a history stack.
- Place a `28pt`-tall capsule search field (`Color.primary.opacity(0.065)`) at the top of the sidebar. Filter tabs by both tab title and setting labels, showing matched setting labels as a `10.5pt` secondary subtitle.
- Group sidebar rows with `12pt` vertical spacers between groups and `2pt` spacing within groups. Each row uses a `22x22` (`r = 6`) vertical-gradient SF Symbol badge (`SettingsBadgeIcon`), `13pt` label, and `Color.primary.opacity(0.085)` (`r = 8`) selection fill.

## Form and Rows

- Wrap every page in `PreferencesForm` (`.formStyle(.grouped)`, `.contentMargins(.top, 0, for: .scrollContent)`, and `DisableScrollBounce`).
- Use `SettingsRowTitle` (`13pt` primary title, optional `11.5pt` secondary description, `2.5pt` spacing).
- Keep descriptions to one short factual line and omit them when the label is self-explanatory.
- Dim dependent disabled rows with `.disabled(!enabled).opacity(enabled ? 1 : 0.5)`.
- Do not repeat the same control pattern purely for decoration.

## Controls and Motion

- Shared spring: `Animation.spring(response: 0.26, dampingFraction: 0.86)`. Respect `accessibilityReduceMotion` everywhere.
- Segmented choice: use `LiquidGlassSegmentedPicker` (not `.pickerStyle(.segmented)`). On press/drag, the lens expands (`1.21x` width, `39pt` height, `1.095x` dual-masked center magnification), interpolates width across unequal segments, and emits `.alignment` haptics on segment crossings.
- Continuous slider with default stop: use `MagneticDetentSlider` (`GlassTrackSlider` with `.glassEffect(.clear/.regular)` expanding knob `24x15` -> `36x26`, center detent at `0.5` with `0.048` snap radius and `.alignment` haptic).
- Discrete slider with confirmation: use `GlassStepSlider`. Commit only on release so cancelling a `.confirmationDialog` lets the knob spring back to the active value.
- Appearance selector: use `AppearanceSchemeCard` (`82x56` wallpaper + miniature window preview, diagonal split for Follow System, `2.5pt` `Color.accentColor` selection ring).
- Storage breakdown: use `StorageBreakdownView` (`8pt` capsule bar, `6pt` minimum sliver, `1.5pt` inter-segment gap, `monospacedDigit` summary and legend).
- Shortcuts: use `AppShortcut`, `GlobalHotkeyManager` (Carbon `RegisterEventHotKey`), `ShortcutRecorderControl` (`136x26` `r = 13` AppKit pill), and `ShortcutSettingRow` (hover-revealed `22x22` circular reset button, `0.14s` `easeOut`). Pause global hotkeys and yield `⌘W` in `NSWindow.performKeyEquivalent` while `ShortcutRecorderControl.activeRecorder != nil`.
- Overlay `ArrowCursorOverlay` on custom SwiftUI controls containing `Text` so AppKit never shows an I-beam cursor.

## Source Map

| Need | File |
| --- | --- |
| Window, toolbar history, sidebar search, split lock | `SettingsUI/Shell/SettingsWindowController.swift` |
| Tab registry, badge palettes, search terms | `SettingsUI/Shell/SettingsTab.swift` |
| Form container, scroll bounce fix, row primitives, badge icon | `SettingsUI/Controls/SettingsForm.swift` |
| Draggable magnifying segmented control | `SettingsUI/Controls/LiquidGlassSegmentedPicker.swift` |
| Detent and discrete Liquid Glass sliders | `SettingsUI/Controls/LiquidGlassSliders.swift` |
| System / Light / Dark preview cards | `SettingsUI/Controls/AppearanceSchemeCard.swift` |
| Segmented storage bar and legend | `SettingsUI/Controls/StorageBreakdownView.swift` |
| Carbon global hotkeys, recorder pill, hover reset row | `SettingsUI/Controls/ShortcutRecorder.swift` |
| Standard macOS menu bar | `SettingsUI/App/ApplicationMenu.swift` |
