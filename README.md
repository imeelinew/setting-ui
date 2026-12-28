# SettingsUI

macOS 27 (Tahoe) settings window in SwiftUI and AppKit. No third-party dependencies.

![SettingsUI](docs/heropage.png)

## Install

Requires macOS 27.0+ and Xcode 27.0+ (Swift 6.4).

```sh
./install.sh
```

Builds `Release` and installs `/Applications/SettingsUI.app`.

Build only:

```sh
xcodebuild -project SettingsUI.xcodeproj -scheme SettingsUI -configuration Release build
```

Regenerate `SettingsUI.xcodeproj` after editing `project.yml`:

```sh
xcodegen generate
```

## Blueprint Studio (Zero-Code Visual Designer & AI-Agent-Native Loop)

`SettingsUI.app` includes **SettingsUI Studio** — a native macOS 27 drag-and-drop designer backed by the real Tahoe Liquid Glass controls and a canonical `settings-ui.json` Blueprint IR:

- **Drag & Drop Visual Canvas**: Drag controls from the palette, reorder tabs/sections/rows, configure badge gradients, SF Symbols, conditional `enabledWhen` dependencies, confirmation dialogs, and AI Agent binding notes (`bindingKey`, `agentNote`).
- **Instant Live Preview (`⌘P`)**: Toggle between `Design` and `Preview` to test real `LiquidGlassSegmentedPicker` physics, `MagneticDetentSlider` haptics, sidebar search, and Light/Dark appearance cards.
- **Human-in-the-Loop AI Agent CLI & MCP**:
  ```sh
  # 1. Validate a blueprint
  ./tools/settings-studio validate examples/standard-app.settings-ui.json

  # 2. Launch native Visual Studio from an Agent (blocks until user clicks "Send to Agent")
  ./tools/settings-studio design ./settings-ui.json

  # 3. Deterministically scaffold compilable Swift 6.4 / macOS 27 SwiftUI code
  ./tools/settings-studio scaffold ./settings-ui.json --out ./GeneratedSettings --include-kit

  # 4. Run stdio MCP server (for Claude Code, Codex, Cursor, Antigravity, etc.)
  ./tools/settings-studio mcp
  ```

## Use with an Agent

```text
Build this app's macOS settings window using https://github.com/imeelinew/setting-ui.
Read skills/macos-settings-ui/SKILL.md, draft settings-ui.json from my app's preferences,
open ./tools/settings-studio design settings-ui.json so I can visually arrange it,
then scaffold and wire the SwiftUI code into my app.
```

Install the skill locally:

```sh
cp -R skills/macos-settings-ui ~/.agents/skills/
```

## Source

| Path | Contents |
| --- | --- |
| `SettingsUI/App/SettingsUIApp.swift` | `NSApplication` entry point, CLI `--design` / `--session` / `--showcase` routing |
| `SettingsUI/App/ApplicationMenu.swift` | Menu bar (App, File, Edit, Studio, Window, Help) |
| `SettingsUI/Shell/SettingsWindowController.swift` | `NSWindow` chrome, `NSSplitViewController` lock, history toolbar, sidebar search |
| `SettingsUI/Shell/SettingsTab.swift` | Tabs, sidebar groups, badge gradients, search terms |
| `SettingsUI/Controls/SettingsForm.swift` | `PreferencesForm`, `DisableScrollBounce`, row views, `SettingsBadgeIcon`, `ArrowCursorOverlay` |
| `SettingsUI/Controls/LiquidGlassSegmentedPicker.swift` | Magnifying-lens segmented control |
| `SettingsUI/Controls/LiquidGlassSliders.swift` | `GlassTrackSlider`, `MagneticDetentSlider`, `GlassStepSlider` |
| `SettingsUI/Controls/AppearanceSchemeCard.swift` | System / Light / Dark preview cards |
| `SettingsUI/Controls/StorageBreakdownView.swift` | Segmented capsule bar and legend |
| `SettingsUI/Controls/ShortcutRecorder.swift` | `AppShortcut`, Carbon `GlobalHotkeyManager`, AppKit recorder pill, reset row |
| `SettingsUI/Studio/` | Blueprint IR models, presets, live renderer, drag-and-drop Studio UI, Agent handoff |
| `schema/settings-blueprint.schema.json` | JSON Schema for `settings-ui.json` (v1) |
| `tools/settings-studio` | Zero-dependency Agent CLI, validator, semantic diff, Swift scaffolder, and stdio MCP server |
| `examples/standard-app.settings-ui.json` | Example Blueprint IR file |
| `SettingsUI/State/DemoSettings.swift` | `@Observable` state |
| `SettingsUI/State/AppIconCache.swift` | LaunchServices lookup and `NSImage` cache |
| `SettingsUI/Pages/` | General, Appearance, Shortcuts, Storage, Privacy, About |
| `skills/macos-settings-ui/SKILL.md` | Agent skill and UI specification |

## License

MIT
