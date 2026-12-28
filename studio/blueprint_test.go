package main

import (
	"encoding/json"
	"strings"
	"testing"
)

func TestPresetsAreValid(t *testing.T) {
	for _, name := range []string{"full", "standard", "menubar", "minimal"} {
		bp := MakePresetBlueprint(name)
		res := ValidateBlueprint(bp)
		if !res.Valid {
			t.Fatalf("preset %q invalid: %+v", name, res.Errors)
		}
		raw, err := EncodeBlueprintJSON(bp)
		if err != nil {
			t.Fatalf("encode %q: %v", name, err)
		}
		var decoded SettingsBlueprint
		if err := json.Unmarshal(raw, &decoded); err != nil {
			t.Fatalf("decode %q: %v", name, err)
		}
		if decoded.AppName != bp.AppName || len(decoded.Tabs) != len(bp.Tabs) {
			t.Fatalf("round-trip mismatch for %q", name)
		}
	}
}

func TestValidationCatchesErrors(t *testing.T) {
	bp := SettingsBlueprint{
		SchemaVersion: 1,
		AppName:       "Broken",
		Window:        BlueprintWindow{Width: 780, Height: 560},
		Tabs: []BlueprintTab{
			{
				ID: "general", Title: "General", Group: 0, Symbol: "gearshape.fill", BadgePreset: "slate",
				Sections: []BlueprintSection{
					{
						ID: "s1",
						Items: []BlueprintItem{
							{
								ID:          "seg",
								Type:        "segmented",
								Title:       "Broken Seg",
								Options:     []string{"OnlyOne"},
								EnabledWhen: "nonExistentToggle",
							},
						},
					},
				},
			},
		},
	}
	res := ValidateBlueprint(bp)
	if res.Valid || len(res.Errors) != 2 {
		t.Fatalf("expected 2 validation errors, got valid=%v errors=%+v", res.Valid, res.Errors)
	}
}

func TestAgentHandoffPromptContainsBlueprint(t *testing.T) {
	bp := MakePresetBlueprint("standard")
	prompt := AgentHandoffPrompt(bp, "/tmp/settings-ui.json")
	if !strings.Contains(prompt, "macos-settings-ui") || !strings.Contains(prompt, `"schemaVersion": 1`) {
		t.Fatalf("unexpected handoff prompt: %s", prompt)
	}
}
