package main

import (
	"math"
	"strings"

	tui "github.com/grindlemire/go-tui"
)

// Theme helpers for the harness story. These build on the shared palette
// system in app.gsx (paletteScheme + tokenStyle/panelStyle/etc in layout.gsx)
// and add the pieces the harness needs: raw tui.Color lookups for input
// gradients, spinner frames, gauges, and the thinking shimmer.

// hColor resolves a palette token to a tui.Color, falling back to magenta so
// mistakes are loud rather than invisible.
func hColor(s paletteScheme, name string) tui.Color {
	c, err := tui.HexColor(s.Color(name).Hex)
	if err != nil {
		return tui.Magenta
	}
	return c
}

// hGradient builds a gradient between two palette tokens.
func hGradient(s paletteScheme, from, to string) tui.Gradient {
	return tui.NewGradient(hColor(s, from), hColor(s, to))
}

var hSpinnerFrames = []string{"⣾", "⣽", "⣻", "⢿", "⡿", "⣟", "⣯", "⣷"}

func hSpinner(frame int) string {
	return hSpinnerFrames[frame%len(hSpinnerFrames)]
}

// hShimmer colors one character of the "thinking" label, sweeping a soft
// accent highlight across the word as phase advances.
func hShimmer(s paletteScheme, index int, phase float64) tui.Style {
	t := (math.Sin(phase-float64(index)*0.55) + 1) / 2
	color := hGradient(s, "fg.muted", "accent").At(t)
	return tui.NewStyle().Foreground(color)
}

// hGauge renders a compact block gauge like "▰▰▰▱▱▱▱▱".
func hGauge(pct float64, width int) string {
	if pct < 0 {
		pct = 0
	}
	if pct > 1 {
		pct = 1
	}
	filled := int(pct*float64(width) + 0.5)
	return strings.Repeat("▰", filled) + strings.Repeat("▱", width-filled)
}

// hGaugeToken picks a semantic color for a utilization gauge.
func hGaugeToken(pct float64) string {
	switch {
	case pct >= 0.85:
		return "danger"
	case pct >= 0.6:
		return "warning"
	default:
		return "success"
	}
}

// hToolToken maps a tool kind to the palette token used for its badge.
func hToolToken(kind toolKind) string {
	switch kind {
	case toolEdit, toolWrite:
		return "warning"
	case toolBash:
		return "accent"
	default:
		return "fg.muted"
	}
}
