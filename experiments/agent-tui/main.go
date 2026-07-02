package main

import (
	"fmt"
	"os"

	tui "github.com/grindlemire/go-tui"
)

func main() {
	opts := []tui.AppOption{tui.WithRootComponent(rootComponent())}
	if storyName() == "harness" {
		opts = append(opts, tui.WithMouse())
	}

	app, err := tui.NewApp(opts...)
	if err != nil {
		fmt.Fprintf(os.Stderr, "Error: %v\n", err)
		os.Exit(1)
	}
	defer app.Close()

	if err := app.Run(); err != nil {
		fmt.Fprintf(os.Stderr, "Error: %v\n", err)
		os.Exit(1)
	}
}

func storyName() string {
	if len(os.Args) > 1 {
		return os.Args[1]
	}
	return ""
}

func rootComponent() tui.Component {
	switch storyName() {
	case "layout":
		return AgentLayout()
	case "harness":
		return Harness()
	default:
		return App()
	}
}
