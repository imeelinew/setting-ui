package main

import (
	"log"
	"os"
	"path/filepath"
	"runtime"

	"github.com/egoist/mygo"
)

func parseLaunchArgs(args []string) (designPath, sessionPath string) {
	for i := 1; i < len(args); i++ {
		switch args[i] {
		case "--design":
			if i+1 < len(args) {
				designPath = args[i+1]
				i++
			}
		case "--session":
			if i+1 < len(args) {
				sessionPath = args[i+1]
				i++
			}
		}
	}
	return designPath, sessionPath
}

func main() {
	designPath, sessionPath := parseLaunchArgs(os.Args)
	isAgentSession := sessionPath != ""
	service := NewStudioService(designPath, sessionPath)

	mygo.Bind(service)

	openMainWindow := func() *mygo.Window {
		title := "SettingsUI Studio"
		if designPath != "" {
			title = "SettingsUI Studio — " + filepath.Base(designPath)
			if isAgentSession {
				title += "（AI Agent 会话）"
			}
		}

		stateKey := "studio-main"
		if isAgentSession {
			stateKey = ""
		}

		win := mygo.NewWindow(mygo.WindowOptions{
			Title:           title,
			Width:           1320,
			Height:          800,
			MinWidth:        960,
			MinHeight:       620,
			TitleBarStyle:   mygo.TitleBarHiddenInset,
			TitleBarHeight:  48,
			BackgroundColor: "light-dark(#ececef, #141518)",
			StateKey:        stateKey,
			URL:             "/",
		})
		service.attachWindow(win)
		win.OnClose(func(e *mygo.CloseEvent) {
			service.completeCancelledOnClose()
		})
		return win
	}

	mygo.App.WhenReady(func() {
		openMainWindow()
	})

	mygo.App.OnWindowAllClosed(func() {
		if isAgentSession || runtime.GOOS != "darwin" {
			mygo.App.Quit()
		}
	})

	mygo.App.OnActivate(func(hasVisibleWindows bool) {
		if !hasVisibleWindows {
			openMainWindow()
		}
	})

	if err := mygo.App.Run(); err != nil {
		log.Fatal(err)
	}
}
