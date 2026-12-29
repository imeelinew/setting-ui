# SettingsUI

macOS 27 settings window in SwiftUI and AppKit. No third-party dependencies.

![SettingsUI](docs/heropage.png)

## Build and run

Requires macOS 27.0+ and Xcode 27.0+ (Swift 6.4).

```sh
./install.sh
```

Builds `Release`, verifies the signature, and launches SettingsUI directly from Xcode’s build directory.

Build only:

```sh
xcodebuild -project SettingsUI.xcodeproj -scheme SettingsUI -configuration Release build
```

Regenerate `SettingsUI.xcodeproj` after editing `project.yml`:

```sh
xcodegen generate
```

## Use with an Agent

```text
Build this app's macOS settings window using https://github.com/imeelinew/setting-ui.
Read skills/macos-settings-ui/SKILL.md and copy the window shell and controls from SettingsUI/ directly.
```

Install the skill locally:

```sh
cp -R skills/macos-settings-ui ~/.agents/skills/
```

## Source

| Path | Contents |
| --- | --- |
| `SettingsUI/App/SettingsUIApp.swift` | `NSApplication` entry point, hotkey registration |
| `SettingsUI/App/ApplicationMenu.swift` | Menu bar (App, File, Edit, Window, Help) |
| `SettingsUI/Shell/SettingsWindowController.swift` | `NSWindow` chrome, `NSSplitViewController` lock, history toolbar, sidebar search |
| `SettingsUI/Shell/SettingsTab.swift` | Tabs, sidebar groups, badge gradients, search terms |
| `SettingsUI/Controls/SettingsForm.swift` | `PreferencesForm`, `DisableScrollBounce`, row views, `SettingsBadgeIcon`, `ArrowCursorOverlay` |
| `SettingsUI/Controls/LiquidGlassSegmentedPicker.swift` | Magnifying-lens segmented control |
| `SettingsUI/Controls/LiquidGlassSliders.swift` | `GlassTrackSlider`, `MagneticDetentSlider`, `GlassStepSlider` |
| `SettingsUI/Controls/AppearanceSchemeCard.swift` | System / Light / Dark preview cards |
| `SettingsUI/Controls/StorageBreakdownView.swift` | Segmented capsule bar and legend |
| `SettingsUI/Controls/ShortcutRecorder.swift` | `AppShortcut`, Carbon `GlobalHotkeyManager`, AppKit recorder pill, reset row |
| `SettingsUI/State/DemoSettings.swift` | `@Observable` state |
| `SettingsUI/State/AppIconCache.swift` | LaunchServices lookup and `NSImage` cache |
| `SettingsUI/Pages/` | General, Appearance, Shortcuts, Storage, Privacy, About |
| `skills/macos-settings-ui/SKILL.md` | Agent skill and UI specification |

## License

MIT
