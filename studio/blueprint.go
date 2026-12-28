package main

import (
	"encoding/json"
	"fmt"
	"regexp"
	"strings"
)

// SettingsBlueprint is the canonical v1 Blueprint IR shared by Human Visual Studio and AI Agents.
type SettingsBlueprint struct {
	SchemaVersion int             `json:"schemaVersion"`
	AppName       string          `json:"appName"`
	Window        BlueprintWindow `json:"window"`
	AgentContext  string          `json:"agentContext,omitempty"`
	Tabs          []BlueprintTab  `json:"tabs"`
}

// BlueprintWindow defines the target macOS settings window dimensions.
type BlueprintWindow struct {
	Width  float64 `json:"width"`
	Height float64 `json:"height"`
}

// BlueprintTab describes a sidebar navigation tab and its grouped form sections.
type BlueprintTab struct {
	ID          string             `json:"id"`
	Title       string             `json:"title"`
	Group       int                `json:"group"`
	Symbol      string             `json:"symbol"`
	BadgePreset string             `json:"badgePreset"`
	Sections    []BlueprintSection `json:"sections"`
}

// BlueprintSection describes a grouped SwiftUI Form section inside a settings page.
type BlueprintSection struct {
	ID     string          `json:"id"`
	Title  string          `json:"title,omitempty"`
	Footer string          `json:"footer,omitempty"`
	Items  []BlueprintItem `json:"items"`
}

// BlueprintConfirmation defines a confirmation dialog attached to a destructive action or step slider.
type BlueprintConfirmation struct {
	Title        string `json:"title"`
	Message      string `json:"message,omitempty"`
	ConfirmLabel string `json:"confirmLabel"`
	Destructive  bool   `json:"destructive"`
}

// BlueprintSheetToggle defines a toggle row inside a modal options sheet.
type BlueprintSheetToggle struct {
	ID          string `json:"id"`
	Title       string `json:"title"`
	Description string `json:"description,omitempty"`
	DefaultBool bool   `json:"defaultBool"`
	EnabledWhen string `json:"enabledWhen,omitempty"`
	BindingKey  string `json:"bindingKey,omitempty"`
}

// BlueprintItem describes a single SettingsUI control row.
type BlueprintItem struct {
	ID          string `json:"id"`
	Type        string `json:"type"`
	Title       string `json:"title"`
	Description string `json:"description,omitempty"`
	EnabledWhen string `json:"enabledWhen,omitempty"`
	BindingKey  string `json:"bindingKey,omitempty"`
	AgentNote   string `json:"agentNote,omitempty"`

	DefaultBool *bool  `json:"defaultBool,omitempty"`
	Symbol      string `json:"symbol,omitempty"`
	BadgePreset string `json:"badgePreset,omitempty"`

	Options       []string `json:"options,omitempty"`
	DefaultOption string   `json:"defaultOption,omitempty"`

	DefaultValue *float64 `json:"defaultValue,omitempty"`
	Detent       *float64 `json:"detent,omitempty"`

	ShortcutScope   string `json:"shortcutScope,omitempty"`
	DefaultShortcut string `json:"defaultShortcut,omitempty"`

	ButtonLabel       string                 `json:"buttonLabel,omitempty"`
	Destructive       *bool                  `json:"destructive,omitempty"`
	ConfirmOnDecrease *bool                  `json:"confirmOnDecrease,omitempty"`
	Confirmation      *BlueprintConfirmation `json:"confirmation,omitempty"`

	SheetItems []BlueprintSheetToggle `json:"sheetItems,omitempty"`

	PrimaryCategoryLabel   string `json:"primaryCategoryLabel,omitempty"`
	PrimaryCategoryMB      *int   `json:"primaryCategoryMB,omitempty"`
	SecondaryCategoryLabel string `json:"secondaryCategoryLabel,omitempty"`
	SecondaryCategoryMB    *int   `json:"secondaryCategoryMB,omitempty"`
	ItemCount              *int   `json:"itemCount,omitempty"`

	SampleApps  []string `json:"sampleApps,omitempty"`
	URL         string   `json:"url,omitempty"`
	VersionText string   `json:"versionText,omitempty"`
}

// ValidationIssue describes a schema or UX guideline finding.
type ValidationIssue struct {
	ID       string `json:"id"`
	Severity string `json:"severity"` // "error" | "warning"
	Message  string `json:"message"`
	TabID    string `json:"tabId,omitempty"`
	ItemID   string `json:"itemId,omitempty"`
}

// ValidationResult summarizes blueprint health.
type ValidationResult struct {
	Valid        bool              `json:"valid"`
	TabCount     int               `json:"tabCount"`
	ControlCount int               `json:"controlCount"`
	Errors       []ValidationIssue `json:"errors"`
	Warnings     []ValidationIssue `json:"warnings"`
}

var (
	idPattern       = regexp.MustCompile(`^[a-zA-Z][a-zA-Z0-9_-]*$`)
	validBadges     = map[string]bool{"slate": true, "pink": true, "indigo": true, "mint": true, "blue": true, "cyan": true, "orange": true, "green": true, "red": true, "purple": true}
	validControls   = map[string]bool{"toggle": true, "badgedToggle": true, "segmented": true, "popup": true, "detentSlider": true, "stepSlider": true, "appearanceCards": true, "shortcut": true, "storageBar": true, "appList": true, "updateBanner": true, "actionButton": true, "linkRow": true, "aboutHeader": true}
	toggleProviders = map[string]bool{"toggle": true, "badgedToggle": true}
)

func boolPtr(v bool) *bool       { return &v }
func floatPtr(v float64) *float64 { return &v }
func intPtr(v int) *int          { return &v }

// ValidateBlueprint checks structural, referential, and SettingsUI design rules.
func ValidateBlueprint(bp SettingsBlueprint) ValidationResult {
	res := ValidationResult{
		Valid:    true,
		TabCount: len(bp.Tabs),
		Errors:   []ValidationIssue{},
		Warnings: []ValidationIssue{},
	}

	if bp.SchemaVersion != 1 {
		res.Errors = append(res.Errors, ValidationIssue{
			ID:       "schemaVersion",
			Severity: "error",
			Message:  fmt.Sprintf("不支持的 schemaVersion %d，应为 1。", bp.SchemaVersion),
		})
	}
	if strings.TrimSpace(bp.AppName) == "" {
		res.Errors = append(res.Errors, ValidationIssue{
			ID:       "appName-empty",
			Severity: "error",
			Message:  "应用名称不能为空。",
		})
	}
	if bp.Window.Width < 720 || bp.Window.Width > 960 {
		res.Errors = append(res.Errors, ValidationIssue{
			ID:       "window-width",
			Severity: "error",
			Message:  fmt.Sprintf("窗口宽度 %.0f 须在 720–960 之间。", bp.Window.Width),
		})
	}
	if bp.Window.Height < 480 || bp.Window.Height > 760 {
		res.Errors = append(res.Errors, ValidationIssue{
			ID:       "window-height",
			Severity: "error",
			Message:  fmt.Sprintf("窗口高度 %.0f 须在 480–760 之间。", bp.Window.Height),
		})
	}
	if len(bp.Tabs) == 0 {
		res.Errors = append(res.Errors, ValidationIssue{
			ID:       "tabs-empty",
			Severity: "error",
			Message:  "蓝图至少需要包含一个标签页。",
		})
	}

	seenTabs := map[string]bool{}
	seenItems := map[string]bool{}

	for _, tab := range bp.Tabs {
		if !idPattern.MatchString(tab.ID) {
			res.Errors = append(res.Errors, ValidationIssue{
				ID:       "invalid-tab-" + tab.ID,
				Severity: "error",
				Message:  fmt.Sprintf("标签页标识 %q 格式无效（需以字母开头）。", tab.ID),
				TabID:    tab.ID,
			})
		} else if seenTabs[tab.ID] {
			res.Errors = append(res.Errors, ValidationIssue{
				ID:       "dup-tab-" + tab.ID,
				Severity: "error",
				Message:  fmt.Sprintf("标签页标识「%s」重复。", tab.ID),
				TabID:    tab.ID,
			})
		}
		seenTabs[tab.ID] = true

		if !validBadges[tab.BadgePreset] {
			res.Errors = append(res.Errors, ValidationIssue{
				ID:       "badge-" + tab.ID,
				Severity: "error",
				Message:  fmt.Sprintf("标签页「%s」使用了未知的徽章色 %q。", tab.Title, tab.BadgePreset),
				TabID:    tab.ID,
			})
		}

		tabToggles := map[string]bool{}
		for _, sec := range tab.Sections {
			for _, item := range sec.Items {
				if toggleProviders[item.Type] && item.ID != "" {
					tabToggles[item.ID] = true
				}
			}
		}

		for _, sec := range tab.Sections {
			for _, item := range sec.Items {
				res.ControlCount++
				if !idPattern.MatchString(item.ID) {
					res.Errors = append(res.Errors, ValidationIssue{
						ID:       "invalid-item-" + item.ID,
						Severity: "error",
						Message:  fmt.Sprintf("控件标识 %q 格式无效（需以字母开头）。", item.ID),
						TabID:    tab.ID,
						ItemID:   item.ID,
					})
				} else if seenItems[item.ID] {
					res.Errors = append(res.Errors, ValidationIssue{
						ID:       "dup-item-" + item.ID,
						Severity: "error",
						Message:  fmt.Sprintf("控件标识「%s」重复。", item.ID),
						TabID:    tab.ID,
						ItemID:   item.ID,
					})
				}
				seenItems[item.ID] = true

				if !validControls[item.Type] {
					res.Errors = append(res.Errors, ValidationIssue{
						ID:       "type-" + item.ID,
						Severity: "error",
						Message:  fmt.Sprintf("未知的控件类型 %q。", item.Type),
						TabID:    tab.ID,
						ItemID:   item.ID,
					})
				}

				if len(item.Description) > 95 {
					res.Warnings = append(res.Warnings, ValidationIssue{
						ID:       "desc-long-" + item.ID,
						Severity: "warning",
						Message:  fmt.Sprintf("「%s」的说明超过单行建议长度（%d 字符）。", item.Title, len(item.Description)),
						TabID:    tab.ID,
						ItemID:   item.ID,
					})
				}

				if item.EnabledWhen != "" {
					if item.EnabledWhen == item.ID {
						res.Errors = append(res.Errors, ValidationIssue{
							ID:       "self-dep-" + item.ID,
							Severity: "error",
							Message:  fmt.Sprintf("「%s」不能依赖自身。", item.Title),
							TabID:    tab.ID,
							ItemID:   item.ID,
						})
					} else if !tabToggles[item.EnabledWhen] {
						res.Errors = append(res.Errors, ValidationIssue{
							ID:       "missing-dep-" + item.ID,
							Severity: "error",
							Message:  fmt.Sprintf("「%s」依赖的开关「%s」在标签页「%s」中不存在。", item.Title, item.EnabledWhen, tab.Title),
							TabID:    tab.ID,
							ItemID:   item.ID,
						})
					}
				}

				switch item.Type {
				case "segmented", "stepSlider", "popup":
					if len(item.Options) < 2 {
						res.Errors = append(res.Errors, ValidationIssue{
							ID:       "options-" + item.ID,
							Severity: "error",
							Message:  fmt.Sprintf("「%s」至少需要 2 个选项。", item.Title),
							TabID:    tab.ID,
							ItemID:   item.ID,
						})
					} else if item.Type == "segmented" && len(item.Options) > 5 {
						res.Warnings = append(res.Warnings, ValidationIssue{
							ID:       "seg-many-" + item.ID,
							Severity: "warning",
							Message:  fmt.Sprintf("「%s」包含 %d 个分段；780pt 窗口下建议 2–4 个。", item.Title, len(item.Options)),
							TabID:    tab.ID,
							ItemID:   item.ID,
						})
					}
				}
			}
		}
	}

	res.Valid = len(res.Errors) == 0
	return res
}

// EncodeBlueprintJSON formats a blueprint cleanly for git diffs and AI Agents.
func EncodeBlueprintJSON(bp SettingsBlueprint) ([]byte, error) {
	if bp.SchemaVersion == 0 {
		bp.SchemaVersion = 1
	}
	if bp.Window.Width == 0 {
		bp.Window.Width = 780
	}
	if bp.Window.Height == 0 {
		bp.Window.Height = 560
	}
	data, err := json.MarshalIndent(bp, "", "  ")
	if err != nil {
		return nil, err
	}
	return append(data, '\n'), nil
}

// AgentHandoffPrompt formats an Agent-ready prompt embedding the skill reference and blueprint JSON.
func AgentHandoffPrompt(bp SettingsBlueprint, blueprintPath string) string {
	raw, err := EncodeBlueprintJSON(bp)
	if err != nil {
		raw = []byte("{}")
	}
	pathLine := ""
	if blueprintPath != "" {
		pathLine = fmt.Sprintf("Blueprint file: `%s`\n\n", blueprintPath)
	}
	return fmt.Sprintf(
		"Implement this macOS 27 (Tahoe) Settings window using the `macos-settings-ui` skill (`skills/macos-settings-ui/SKILL.md`) and the `SettingsUI/Shell/` + `SettingsUI/Controls/` components directly.\n\n"+
			"%sFollow every tab, sidebar group, badge preset, section, control type, `enabledWhen` dependency, `confirmation`, `bindingKey`, and `agentNote` in the blueprint below. Never substitute stock `.segmented` pickers for `LiquidGlassSegmentedPicker` or stock SwiftUI sliders for `MagneticDetentSlider` / `GlassStepSlider`.\n\n"+
			"```json\n%s\n```",
		pathLine,
		strings.TrimSpace(string(raw)),
	)
}

// MakePresetBlueprint returns one of the built-in SettingsUI Studio starter templates.
func MakePresetBlueprint(preset string) SettingsBlueprint {
	switch preset {
	case "minimal":
		return SettingsBlueprint{
			SchemaVersion: 1,
			AppName:       "我的应用",
			Window:        BlueprintWindow{Width: 780, Height: 560},
			Tabs: []BlueprintTab{
				{
					ID: "general", Title: "通用", Group: 0, Symbol: "gearshape.fill", BadgePreset: "slate",
					Sections: []BlueprintSection{
						{
							ID: "general-main", Title: "常规",
							Items: []BlueprintItem{
								{ID: "launchAtLogin", Type: "toggle", Title: "登录时启动", DefaultBool: boolPtr(true), BindingKey: "settings.launchAtLogin"},
							},
						},
					},
				},
			},
		}
	case "menubar":
		return SettingsBlueprint{
			SchemaVersion: 1,
			AppName:       "QuickClip",
			Window:        BlueprintWindow{Width: 780, Height: 560},
			AgentContext:  "轻量菜单栏工具应用，包含全局快捷键、音效反馈与隐私排除列表。",
			Tabs: []BlueprintTab{
				{
					ID: "general", Title: "通用", Group: 0, Symbol: "gearshape.fill", BadgePreset: "slate",
					Sections: []BlueprintSection{
						{
							ID: "mb-updates",
							Items: []BlueprintItem{
								{
									ID: "updates", Type: "updateBanner", Title: "QuickClip 已是最新版本",
									Description: "上次检查：刚刚", ButtonLabel: "立即检查",
									Options: []string{"稳定版", "测试版"}, DefaultOption: "稳定版",
									SheetItems: []BlueprintSheetToggle{
										{ID: "autoCheck", Title: "自动检查更新", DefaultBool: true},
									},
								},
							},
						},
						{
							ID: "mb-behavior", Title: "行为",
							Items: []BlueprintItem{
								{ID: "launchAtLogin", Type: "toggle", Title: "登录时启动", DefaultBool: boolPtr(true), BindingKey: "settings.launchAtLogin", AgentNote: "接入 SMAppService.mainApp"},
								{ID: "soundEnabled", Type: "toggle", Title: "播放提示音", DefaultBool: boolPtr(true), BindingKey: "settings.soundEnabled"},
								{ID: "soundVolume", Type: "detentSlider", Title: "提示音量", EnabledWhen: "soundEnabled", DefaultValue: floatPtr(0.5), Detent: floatPtr(0.5), BindingKey: "settings.soundVolume"},
							},
						},
					},
				},
				{
					ID: "shortcuts", Title: "快捷键", Group: 1, Symbol: "command", BadgePreset: "indigo",
					Sections: []BlueprintSection{
						{
							ID: "mb-sc", Title: "全局",
							Items: []BlueprintItem{
								{ID: "openPanel", Type: "shortcut", Title: "打开快捷面板", ShortcutScope: "global", DefaultShortcut: "⇧⌘V", BindingKey: "shortcuts.openPanel"},
							},
						},
					},
				},
				{
					ID: "privacy", Title: "隐私", Group: 1, Symbol: "hand.raised.fill", BadgePreset: "blue",
					Sections: []BlueprintSection{
						{
							ID: "mb-ignored", Title: "排除的应用", Footer: "来自所选应用的内容将自动忽略，不会被记录。",
							Items: []BlueprintItem{
								{ID: "ignoredApps", Type: "appList", Title: "排除的应用", SampleApps: []string{"com.apple.keychainaccess", "com.apple.Passwords"}, BindingKey: "settings.ignoredApps"},
							},
						},
					},
				},
			},
		}
	case "standard":
		return SettingsBlueprint{
			SchemaVersion: 1,
			AppName:       "我的应用",
			Window:        BlueprintWindow{Width: 780, Height: 560},
			AgentContext:  "标准 macOS 27 设置窗口，基于 @Observable AppSettings 状态模型。",
			Tabs: []BlueprintTab{
				{
					ID: "general", Title: "通用", Group: 0, Symbol: "gearshape.fill", BadgePreset: "slate",
					Sections: []BlueprintSection{
						{
							ID: "gen-startup", Title: "启动",
							Items: []BlueprintItem{
								{ID: "launchAtLogin", Type: "toggle", Title: "登录时启动", DefaultBool: boolPtr(true), BindingKey: "settings.launchAtLogin", AgentNote: "绑定到 SMAppService.mainApp"},
								{ID: "showMenuBar", Type: "toggle", Title: "在菜单栏显示图标", Description: "在菜单栏常驻快捷入口", DefaultBool: boolPtr(true), BindingKey: "settings.showMenuBarIcon"},
							},
						},
						{
							ID: "gen-interface", Title: "界面",
							Items: []BlueprintItem{
								{ID: "density", Type: "segmented", Title: "信息密度", Options: []string{"紧凑", "适中", "宽松"}, DefaultOption: "适中", BindingKey: "settings.density"},
							},
						},
					},
				},
				{
					ID: "appearance", Title: "外观", Group: 0, Symbol: "paintpalette.fill", BadgePreset: "pink",
					Sections: []BlueprintSection{
						{
							ID: "app-theme", Title: "外观主题",
							Items: []BlueprintItem{
								{ID: "colorScheme", Type: "appearanceCards", Title: "外观主题", DefaultOption: "system", BindingKey: "settings.appearance"},
							},
						},
					},
				},
				{
					ID: "shortcuts", Title: "快捷键", Group: 1, Symbol: "command", BadgePreset: "indigo",
					Sections: []BlueprintSection{
						{
							ID: "sc-global", Title: "全局",
							Items: []BlueprintItem{
								{ID: "toggleWindow", Type: "shortcut", Title: "呼出主窗口", ShortcutScope: "global", DefaultShortcut: "⌥Space", BindingKey: "shortcuts.toggleWindow"},
							},
						},
					},
				},
				{
					ID: "about", Title: "关于", Group: 2, Symbol: "info.circle.fill", BadgePreset: "cyan",
					Sections: []BlueprintSection{
						{
							ID: "about-main",
							Items: []BlueprintItem{
								{ID: "aboutHeader", Type: "aboutHeader", Title: "我的应用", VersionText: "1.0.0 (1)"},
							},
						},
					},
				},
			},
		}
	default: // "full"
		return SettingsBlueprint{
			SchemaVersion: 1,
			AppName:       "SettingsUI",
			Window:        BlueprintWindow{Width: 780, Height: 560},
			AgentContext:  "原生 macOS 27 (Tahoe) 设置窗口，使用 @Observable 状态与 SettingsUI Liquid Glass 控件。",
			Tabs: []BlueprintTab{
				{
					ID: "general", Title: "通用", Group: 0, Symbol: "gearshape.fill", BadgePreset: "slate",
					Sections: []BlueprintSection{
						{
							ID: "general-updates",
							Items: []BlueprintItem{
								{
									ID: "updateBanner", Type: "updateBanner", Title: "SettingsUI 已是最新版本",
									Description: "上次检查：刚刚", ButtonLabel: "立即检查",
									AgentNote: "接入自动更新检查与发布通道切换。",
									Options:   []string{"稳定版", "测试版"}, DefaultOption: "稳定版",
									SheetItems: []BlueprintSheetToggle{
										{ID: "autoCheckUpdates", Title: "自动检查更新", DefaultBool: true},
										{ID: "autoDownloadUpdates", Title: "有新版本时自动下载", Description: "将在下次启动时自动安装", DefaultBool: false, EnabledWhen: "autoCheckUpdates"},
									},
								},
							},
						},
						{
							ID: "general-toggles", Title: "开关选项",
							Items: []BlueprintItem{
								{ID: "plainToggle", Type: "toggle", Title: "基础开关", DefaultBool: boolPtr(false), BindingKey: "settings.plainToggle"},
								{ID: "parentToggle", Type: "toggle", Title: "主控开关", Description: "开启后允许配置下方关联项", DefaultBool: boolPtr(true), BindingKey: "settings.parentToggle"},
								{ID: "dependentToggle", Type: "toggle", Title: "关联开关", EnabledWhen: "parentToggle", DefaultBool: boolPtr(true), BindingKey: "settings.dependentToggle"},
							},
						},
						{
							ID: "general-segmented", Title: "分段控件",
							Items: []BlueprintItem{
								{ID: "segmentOption", Type: "segmented", Title: "液态玻璃透镜", Options: []string{"紧凑", "均衡", "舒适"}, DefaultOption: "紧凑", BindingKey: "settings.segmentOption"},
							},
						},
					},
				},
				{
					ID: "appearance", Title: "外观", Group: 0, Symbol: "paintpalette.fill", BadgePreset: "pink",
					Sections: []BlueprintSection{
						{
							ID: "appearance-scheme", Title: "外观模式",
							Items: []BlueprintItem{
								{ID: "colorScheme", Type: "appearanceCards", Title: "外观模式", DefaultOption: "system", BindingKey: "settings.appearance", AgentNote: "同步应用到 NSApp.appearance（自动 / 浅色 / 深色）。"},
							},
						},
						{
							ID: "appearance-slider", Title: "磁吸滑块",
							Items: []BlueprintItem{
								{ID: "sliderEnabled", Type: "toggle", Title: "启用音效", DefaultBool: boolPtr(true), BindingKey: "settings.sliderEnabled"},
								{ID: "detentValue", Type: "detentSlider", Title: "提示音量", EnabledWhen: "sliderEnabled", DefaultValue: floatPtr(0.5), Detent: floatPtr(0.5), BindingKey: "settings.detentValue"},
							},
						},
						{
							ID: "appearance-badge", Title: "图标开关",
							Items: []BlueprintItem{
								{ID: "badgedToggle", Type: "badgedToggle", Title: "渐变徽章行", DefaultBool: boolPtr(true), Symbol: "bell.fill", BadgePreset: "orange", BindingKey: "settings.badgedToggle"},
							},
						},
					},
				},
				{
					ID: "shortcuts", Title: "快捷键", Group: 1, Symbol: "command", BadgePreset: "indigo",
					Sections: []BlueprintSection{
						{
							ID: "shortcuts-global", Title: "全局快捷键",
							Items: []BlueprintItem{
								{ID: "showWindow", Type: "shortcut", Title: "全局呼出热键", ShortcutScope: "global", DefaultShortcut: "⌥Space", BindingKey: "shortcuts.showWindow", AgentNote: "使用 Carbon GlobalHotkeyManager 注册全局热键。"},
							},
						},
						{
							ID: "shortcuts-local", Title: "应用内快捷键",
							Items: []BlueprintItem{
								{ID: "quickAction", Type: "shortcut", Title: "快捷指令", ShortcutScope: "local", DefaultShortcut: "⌘K", BindingKey: "shortcuts.quickAction"},
							},
						},
					},
				},
				{
					ID: "storage", Title: "存储空间", Group: 2, Symbol: "internaldrive.fill", BadgePreset: "mint",
					Sections: []BlueprintSection{
						{
							ID: "storage-bar", Title: "容量概览",
							Items: []BlueprintItem{
								{ID: "storageUsage", Type: "storageBar", Title: "已用空间", PrimaryCategoryLabel: "媒体资源", PrimaryCategoryMB: intPtr(148), SecondaryCategoryLabel: "数据库与索引", SecondaryCategoryMB: intPtr(42), ItemCount: intPtr(1284), BindingKey: "settings.storage"},
							},
						},
						{
							ID: "storage-step", Title: "步进滑块",
							Items: []BlueprintItem{
								{
									ID: "retention", Type: "stepSlider", Title: "历史保留时长",
									Options: []string{"1 天", "1 周", "1 个月", "3 个月", "1 年", "永久"}, DefaultOption: "3 个月",
									ConfirmOnDecrease: boolPtr(true),
									Confirmation: &BlueprintConfirmation{
										Title:        "确认缩短保留时长？",
										Message:      "超出所选时长的历史记录将被永久删除。",
										ConfirmLabel: "删除并更改",
										Destructive:  true,
									},
									BindingKey: "settings.retention",
									AgentNote:  "仅在调短保留时长时弹出二次确认弹窗。",
								},
							},
						},
						{
							ID: "storage-clear", Title: "危险操作",
							Items: []BlueprintItem{
								{
									ID: "clearData", Type: "actionButton", Title: "本地数据", ButtonLabel: "清空…",
									Destructive: boolPtr(true),
									Confirmation: &BlueprintConfirmation{
										Title:        "确认清空本地数据？",
										Message:      "此操作不可撤销。",
										ConfirmLabel: "清空数据",
										Destructive:  true,
									},
									BindingKey: "settings.clearStorageData",
								},
							},
						},
					},
				},
				{
					ID: "privacy", Title: "隐私", Group: 2, Symbol: "hand.raised.fill", BadgePreset: "blue",
					Sections: []BlueprintSection{
						{
							ID: "privacy-apps", Title: "排除应用列表", Footer: "所选应用将自动被排除。",
							Items: []BlueprintItem{
								{ID: "ignoredApps", Type: "appList", Title: "排除应用列表", SampleApps: []string{"com.apple.keychainaccess", "com.apple.Passwords"}, BindingKey: "settings.ignoredApps"},
							},
						},
					},
				},
				{
					ID: "about", Title: "关于", Group: 3, Symbol: "info.circle.fill", BadgePreset: "cyan",
					Sections: []BlueprintSection{
						{
							ID: "about-header",
							Items: []BlueprintItem{
								{ID: "appInfo", Type: "aboutHeader", Title: "SettingsUI", VersionText: "1.0.0 (1)"},
							},
						},
						{
							ID: "about-links", Title: "相关链接",
							Items: []BlueprintItem{
								{ID: "repoLink", Type: "linkRow", Title: "项目主页", ButtonLabel: "example.com/settings-ui", URL: "https://example.com/settings-ui"},
							},
						},
					},
				},
			},
		}
	}
}
