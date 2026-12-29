package main

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"sync"
	"time"

	"github.com/egoist/mygo"
)

// StudioInitState is fetched by the frontend on startup.
type StudioInitState struct {
	Blueprint      SettingsBlueprint `json:"blueprint"`
	FilePath       string            `json:"filePath"`
	IsAgentSession bool              `json:"isAgentSession"`
	Validation     ValidationResult  `json:"validation"`
}

// StudioDocumentResult returns a loaded or reloaded blueprint alongside its path and validation.
type StudioDocumentResult struct {
	Canceled   bool              `json:"canceled"`
	Blueprint  SettingsBlueprint `json:"blueprint"`
	FilePath   string            `json:"filePath"`
	Validation ValidationResult  `json:"validation"`
}

// SaveResult describes the outcome of saving a blueprint JSON file.
type SaveResult struct {
	Canceled   bool             `json:"canceled"`
	FilePath   string           `json:"filePath"`
	Validation ValidationResult `json:"validation"`
}

// ExportSwiftResult describes the outcome of scaffolding Swift 6.4 files.
type ExportSwiftResult struct {
	Canceled       bool     `json:"canceled"`
	OutDir         string   `json:"outDir"`
	GeneratedFiles []string `json:"generatedFiles"`
}

// ExternalReloadEvent notifies the frontend when an AI Agent updates the open blueprint JSON on disk.
var ExternalReloadEvent = mygo.NewEvent[StudioDocumentResult]("externalReload")

// StudioService exposes file I/O, validation, clipboard, Swift scaffolding, and Agent session handoff to the frontend.
type StudioService struct {
	mu               sync.Mutex
	filePath         string
	sessionPath      string
	initialBlueprint SettingsBlueprint
	lastWritten      []byte
	lastModTime      time.Time
	sessionCompleted bool
	win              *mygo.Window
}

// NewStudioService constructs a StudioService from parsed CLI launch arguments.
func NewStudioService(designPath, sessionPath string) *StudioService {
	svc := &StudioService{
		filePath:    designPath,
		sessionPath: sessionPath,
	}

	if designPath != "" {
		abs, err := filepath.Abs(designPath)
		if err == nil {
			svc.filePath = abs
		}
		if data, err := os.ReadFile(svc.filePath); err == nil {
			var decoded SettingsBlueprint
			if json.Unmarshal(data, &decoded) == nil && len(decoded.Tabs) > 0 {
				svc.initialBlueprint = decoded
				if info, statErr := os.Stat(svc.filePath); statErr == nil {
					svc.lastModTime = info.ModTime()
				}
				return svc
			}
		}
		// Missing or empty target path: seed with the standard template.
		starter := MakePresetBlueprint("standard")
		svc.initialBlueprint = starter
		if data, err := EncodeBlueprintJSON(starter); err == nil {
			_ = os.MkdirAll(filepath.Dir(svc.filePath), 0o755)
			if os.WriteFile(svc.filePath, data, 0o644) == nil {
				svc.lastWritten = data
				if info, statErr := os.Stat(svc.filePath); statErr == nil {
					svc.lastModTime = info.ModTime()
				}
			}
		}
		return svc
	}

	svc.initialBlueprint = MakePresetBlueprint("full")
	return svc
}

func (s *StudioService) attachWindow(win *mygo.Window) {
	s.mu.Lock()
	s.win = win
	s.mu.Unlock()
	go s.watchExternalChanges(win)
}

func (s *StudioService) watchExternalChanges(win *mygo.Window) {
	ticker := time.NewTicker(900 * time.Millisecond)
	defer ticker.Stop()

	for range ticker.C {
		s.mu.Lock()
		path := s.filePath
		prevMod := s.lastModTime
		lastWritten := s.lastWritten
		s.mu.Unlock()

		if path == "" {
			continue
		}
		info, err := os.Stat(path)
		if err != nil || !info.ModTime().After(prevMod) {
			continue
		}
		data, err := os.ReadFile(path)
		if err != nil {
			continue
		}
		s.mu.Lock()
		s.lastModTime = info.ModTime()
		sameAsOwnWrite := len(lastWritten) > 0 && bytes.Equal(data, lastWritten)
		if sameAsOwnWrite {
			s.lastWritten = nil
		}
		s.mu.Unlock()
		if sameAsOwnWrite {
			continue
		}

		var decoded SettingsBlueprint
		if json.Unmarshal(data, &decoded) != nil || len(decoded.Tabs) == 0 {
			continue
		}
		payload := StudioDocumentResult{
			Blueprint:  decoded,
			FilePath:   path,
			Validation: ValidateBlueprint(decoded),
		}
		if ExternalReloadEvent.Emit(win, payload) != nil {
			return // window closed
		}
	}
}

// InitialState returns the startup blueprint, active path, and session mode.
func (s *StudioService) InitialState() StudioInitState {
	s.mu.Lock()
	defer s.mu.Unlock()
	return StudioInitState{
		Blueprint:      s.initialBlueprint,
		FilePath:       s.filePath,
		IsAgentSession: s.sessionPath != "",
		Validation:     ValidateBlueprint(s.initialBlueprint),
	}
}

// LoadPreset returns one of the built-in templates ("full", "standard", "menubar", "minimal").
func (s *StudioService) LoadPreset(preset string) StudioDocumentResult {
	bp := MakePresetBlueprint(preset)
	return StudioDocumentResult{
		Blueprint:  bp,
		Validation: ValidateBlueprint(bp),
	}
}

// Validate checks a blueprint against the canonical v1 schema and UX guidelines.
func (s *StudioService) Validate(bp SettingsBlueprint) ValidationResult {
	return ValidateBlueprint(bp)
}

// HandoffPrompt builds a self-contained AI Agent prompt containing the blueprint JSON.
func (s *StudioService) HandoffPrompt(bp SettingsBlueprint, filePath string) string {
	return AgentHandoffPrompt(bp, filePath)
}

// CopyText copies text to the native OS clipboard.
func (s *StudioService) CopyText(text string) {
	mygo.Clipboard.WriteText(text)
}

// OpenBlueprint opens a native file sheet to load a settings-ui.json blueprint.
func (s *StudioService) OpenBlueprint(ctx context.Context) (StudioDocumentResult, error) {
	paths, err := mygo.Dialog.Open(mygo.OpenDialogOptions{
		Parent: mygo.CallerWindow(ctx),
		Title:  "打开 SettingsUI 蓝图",
		Filters: []mygo.FileFilter{
			{Name: "JSON 蓝图", Extensions: []string{"json"}},
		},
	})
	if err != nil {
		return StudioDocumentResult{}, err
	}
	if len(paths) == 0 {
		return StudioDocumentResult{Canceled: true}, nil
	}
	return s.loadFromPath(paths[0])
}

func (s *StudioService) loadFromPath(path string) (StudioDocumentResult, error) {
	data, err := os.ReadFile(path)
	if err != nil {
		return StudioDocumentResult{}, err
	}
	var decoded SettingsBlueprint
	if err := json.Unmarshal(data, &decoded); err != nil {
		return StudioDocumentResult{}, fmt.Errorf("invalid blueprint JSON: %w", err)
	}
	s.mu.Lock()
	s.filePath = path
	s.initialBlueprint = decoded
	if info, statErr := os.Stat(path); statErr == nil {
		s.lastModTime = info.ModTime()
	}
	win := s.win
	s.mu.Unlock()
	if win != nil {
		win.SetTitle("SettingsUI Studio — " + filepath.Base(path))
	}
	return StudioDocumentResult{
		Blueprint:  decoded,
		FilePath:   path,
		Validation: ValidateBlueprint(decoded),
	}, nil
}

// SaveBlueprint writes the blueprint JSON to the current path or opens a native Save sheet.
func (s *StudioService) SaveBlueprint(ctx context.Context, bp SettingsBlueprint, saveAs bool) (SaveResult, error) {
	s.mu.Lock()
	target := s.filePath
	s.mu.Unlock()

	if saveAs || target == "" {
		defaultName := "settings-ui.json"
		if target != "" {
			defaultName = filepath.Base(target)
		}
		chosen, err := mygo.Dialog.Save(mygo.SaveDialogOptions{
			Parent:      mygo.CallerWindow(ctx),
			Title:       "保存 SettingsUI 蓝图",
			DefaultPath: defaultName,
			Filters: []mygo.FileFilter{
				{Name: "JSON 蓝图", Extensions: []string{"json"}},
			},
		})
		if err != nil {
			return SaveResult{}, err
		}
		if chosen == "" {
			return SaveResult{Canceled: true}, nil
		}
		target = chosen
	}

	if err := s.writeBlueprintToPath(bp, target); err != nil {
		return SaveResult{}, err
	}
	return SaveResult{
		FilePath:   target,
		Validation: ValidateBlueprint(bp),
	}, nil
}

func (s *StudioService) writeBlueprintToPath(bp SettingsBlueprint, path string) error {
	data, err := EncodeBlueprintJSON(bp)
	if err != nil {
		return err
	}
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return err
	}
	if err := os.WriteFile(path, data, 0o644); err != nil {
		return err
	}
	s.mu.Lock()
	s.filePath = path
	s.initialBlueprint = bp
	s.lastWritten = data
	if info, statErr := os.Stat(path); statErr == nil {
		s.lastModTime = info.ModTime()
	}
	win := s.win
	s.mu.Unlock()
	if win != nil {
		suffix := ""
		if s.sessionPath != "" {
			suffix = "（AI Agent 会话）"
		}
		win.SetTitle("SettingsUI Studio — " + filepath.Base(path) + suffix)
	}
	return nil
}

// ExportSwift lets the user pick a folder and deterministically scaffolds compilable Swift 6.4 SwiftUI files.
func (s *StudioService) ExportSwift(ctx context.Context, bp SettingsBlueprint, includeControls bool) (ExportSwiftResult, error) {
	val := ValidateBlueprint(bp)
	if !val.Valid {
		return ExportSwiftResult{}, errors.New("请先修复校验错误，再导出 Swift 代码")
	}

	dirs, err := mygo.Dialog.Open(mygo.OpenDialogOptions{
		Parent:    mygo.CallerWindow(ctx),
		Title:     "选择 SwiftUI 设置页导出目录",
		Directory: true,
	})
	if err != nil {
		return ExportSwiftResult{}, err
	}
	if len(dirs) == 0 {
		return ExportSwiftResult{Canceled: true}, nil
	}
	outDir := dirs[0]

	cliPath := locateSettingsStudioCLI()
	if cliPath == "" {
		return ExportSwiftResult{}, errors.New("could not locate tools/settings-studio scaffolder")
	}

	tmpFile, err := os.CreateTemp("", "settingsui-export-*.json")
	if err != nil {
		return ExportSwiftResult{}, err
	}
	tmpPath := tmpFile.Name()
	_ = tmpFile.Close()
	defer os.Remove(tmpPath)

	data, err := EncodeBlueprintJSON(bp)
	if err != nil {
		return ExportSwiftResult{}, err
	}
	if err := os.WriteFile(tmpPath, data, 0o644); err != nil {
		return ExportSwiftResult{}, err
	}

	args := []string{"scaffold", tmpPath, "--out", outDir}
	if includeControls {
		args = append(args, "--include-controls")
	}
	out, err := exec.CommandContext(ctx, cliPath, args...).CombinedOutput()
	if err != nil {
		return ExportSwiftResult{}, fmt.Errorf("scaffold failed: %s", string(out))
	}

	var parsed struct {
		OutDir         string   `json:"outDir"`
		GeneratedFiles []string `json:"generatedFiles"`
	}
	if err := json.Unmarshal(out, &parsed); err != nil {
		return ExportSwiftResult{OutDir: outDir}, nil
	}
	return ExportSwiftResult{
		OutDir:         parsed.OutDir,
		GeneratedFiles: parsed.GeneratedFiles,
	}, nil
}

func locateSettingsStudioCLI() string {
	var candidates []string
	if cwd, err := os.Getwd(); err == nil {
		candidates = append(candidates,
			filepath.Join(cwd, "tools", "settings-studio"),
			filepath.Join(cwd, "..", "tools", "settings-studio"),
		)
	}
	if exe, err := os.Executable(); err == nil {
		dir := filepath.Dir(exe)
		for i := 0; i < 6; i++ {
			candidates = append(candidates, filepath.Join(dir, "tools", "settings-studio"))
			dir = filepath.Dir(dir)
		}
	}
	for _, c := range candidates {
		if info, err := os.Stat(c); err == nil && !info.IsDir() {
			return c
		}
	}
	return ""
}

// CompleteAgentSession finishes an AI Agent `--design --session` run and exits cleanly.
func (s *StudioService) CompleteAgentSession(bp SettingsBlueprint, applied bool) error {
	s.mu.Lock()
	if s.sessionCompleted {
		s.mu.Unlock()
		return nil
	}
	s.sessionCompleted = true
	bpPath := s.filePath
	resPath := s.sessionPath
	s.mu.Unlock()

	if applied && bpPath != "" {
		if err := s.writeBlueprintToPath(bp, bpPath); err != nil {
			return err
		}
	}

	if resPath != "" {
		val := ValidateBlueprint(bp)
		status := "cancelled"
		if applied {
			status = "applied"
		}
		payload := map[string]any{
			"status":        status,
			"blueprintPath": bpPath,
			"tabCount":      val.TabCount,
			"controlCount":  val.ControlCount,
			"errorCount":    len(val.Errors),
			"warningCount":  len(val.Warnings),
		}
		if raw, err := json.MarshalIndent(payload, "", "  "); err == nil {
			_ = os.WriteFile(resPath, raw, 0o644)
		}
	}

	go func() {
		time.Sleep(60 * time.Millisecond)
		mygo.App.Quit()
	}()
	return nil
}

func (s *StudioService) completeCancelledOnClose() {
	s.mu.Lock()
	needsCancel := s.sessionPath != "" && !s.sessionCompleted
	bp := s.initialBlueprint
	s.mu.Unlock()
	if needsCancel {
		_ = s.CompleteAgentSession(bp, false)
	}
}
