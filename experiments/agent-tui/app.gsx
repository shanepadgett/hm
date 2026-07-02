package main

import (
	"fmt"

	tui "github.com/grindlemire/go-tui"
)

type paletteApp struct {
	theme *tui.State[int]
	mode  *tui.State[int]
}

type paletteColor struct {
	Name  string
	Hex   string
	Usage string
}

type paletteScheme struct {
	Name       string
	Mode       string
	Background paletteColor
	Colors     []paletteColor
}

type paletteTheme struct {
	Name  string
	Dark  paletteScheme
	Light paletteScheme
}

func (s paletteScheme) Color(name string) paletteColor {
	if s.Background.Name == name {
		return s.Background
	}
	for _, color := range s.Colors {
		if color.Name == name {
			return color
		}
	}
	return paletteColor{Name: name, Hex: "#ffffff"}
}

var paletteThemes = []paletteTheme{
	{
		Name: "default",
		Dark: paletteScheme{
			Name:       "default",
			Mode:       "dark",
			Background: paletteColor{Name: "bg.default", Hex: "#0d1117", Usage: "app background"},
			Colors: []paletteColor{
			{Name: "bg.panel", Hex: "#161b22", Usage: "panels"},
			{Name: "bg.elevated", Hex: "#21262d", Usage: "active blocks"},
			{Name: "fg.default", Hex: "#e6edf3", Usage: "main text"},
			{Name: "fg.muted", Hex: "#8b949e", Usage: "metadata"},
			{Name: "border.default", Hex: "#30363d", Usage: "quiet borders"},
			{Name: "border.focus", Hex: "#58a6ff", Usage: "focused borders"},
			{Name: "accent", Hex: "#7c3aed", Usage: "agent accent"},
			{Name: "success", Hex: "#3fb950", Usage: "ok state"},
			{Name: "warning", Hex: "#d29922", Usage: "warn state"},
			{Name: "danger", Hex: "#f85149", Usage: "error state"},
			{Name: "diff.add", Hex: "#238636", Usage: "added lines"},
			{Name: "diff.remove", Hex: "#da3633", Usage: "removed lines"},
			},
		},
		Light: paletteScheme{
			Name:       "default",
			Mode:       "light",
			Background: paletteColor{Name: "bg.default", Hex: "#f6f8fa", Usage: "app background"},
			Colors: []paletteColor{
			{Name: "bg.panel", Hex: "#ffffff", Usage: "panels"},
			{Name: "bg.elevated", Hex: "#eaeef2", Usage: "active blocks"},
			{Name: "fg.default", Hex: "#24292f", Usage: "main text"},
			{Name: "fg.muted", Hex: "#57606a", Usage: "metadata"},
			{Name: "border.default", Hex: "#d0d7de", Usage: "quiet borders"},
			{Name: "border.focus", Hex: "#0969da", Usage: "focused borders"},
			{Name: "accent", Hex: "#8250df", Usage: "agent accent"},
			{Name: "success", Hex: "#1a7f37", Usage: "ok state"},
			{Name: "warning", Hex: "#9a6700", Usage: "warn state"},
			{Name: "danger", Hex: "#cf222e", Usage: "error state"},
			{Name: "diff.add", Hex: "#dafbe1", Usage: "added lines"},
			{Name: "diff.remove", Hex: "#ffebe9", Usage: "removed lines"},
			},
		},
	},
	{
		Name: "grove",
		Dark: paletteScheme{
			Name:       "grove",
			Mode:       "dark",
			Background: paletteColor{Name: "bg.default", Hex: "#1f2520", Usage: "app background"},
			Colors: []paletteColor{
				{Name: "bg.panel", Hex: "#272e28", Usage: "panels"},
				{Name: "bg.elevated", Hex: "#30382f", Usage: "active blocks"},
				{Name: "fg.default", Hex: "#d8d3ba", Usage: "main text"},
				{Name: "fg.muted", Hex: "#9da18b", Usage: "metadata"},
				{Name: "border.default", Hex: "#3f4a3f", Usage: "quiet borders"},
				{Name: "border.focus", Hex: "#a7c080", Usage: "focused borders"},
				{Name: "accent", Hex: "#7fbbb3", Usage: "agent accent"},
				{Name: "success", Hex: "#a7c080", Usage: "ok state"},
				{Name: "warning", Hex: "#dbbc7f", Usage: "warn state"},
				{Name: "danger", Hex: "#e67e80", Usage: "error state"},
				{Name: "diff.add", Hex: "#3c4f34", Usage: "added lines"},
				{Name: "diff.remove", Hex: "#543a3a", Usage: "removed lines"},
			},
		},
		Light: paletteScheme{
			Name:       "grove",
			Mode:       "light",
			Background: paletteColor{Name: "bg.default", Hex: "#f3ead3", Usage: "app background"},
			Colors: []paletteColor{
				{Name: "bg.panel", Hex: "#fff8e8", Usage: "panels"},
				{Name: "bg.elevated", Hex: "#e6ddc6", Usage: "active blocks"},
				{Name: "fg.default", Hex: "#4f5b46", Usage: "main text"},
				{Name: "fg.muted", Hex: "#7a8068", Usage: "metadata"},
				{Name: "border.default", Hex: "#d5c9aa", Usage: "quiet borders"},
				{Name: "border.focus", Hex: "#8da101", Usage: "focused borders"},
				{Name: "accent", Hex: "#35a77c", Usage: "agent accent"},
				{Name: "success", Hex: "#8da101", Usage: "ok state"},
				{Name: "warning", Hex: "#dfa000", Usage: "warn state"},
				{Name: "danger", Hex: "#f85552", Usage: "error state"},
				{Name: "diff.add", Hex: "#e5edc4", Usage: "added lines"},
				{Name: "diff.remove", Hex: "#f8d9d5", Usage: "removed lines"},
			},
		},
	},
	{
		Name: "slate",
		Dark: paletteScheme{
			Name:       "slate",
			Mode:       "dark",
			Background: paletteColor{Name: "bg.default", Hex: "#020617", Usage: "app background"},
			Colors: []paletteColor{
				{Name: "bg.panel", Hex: "#0f172a", Usage: "panels"},
				{Name: "bg.elevated", Hex: "#1e293b", Usage: "active blocks"},
				{Name: "fg.default", Hex: "#e2e8f0", Usage: "main text"},
				{Name: "fg.muted", Hex: "#94a3b8", Usage: "metadata"},
				{Name: "border.default", Hex: "#334155", Usage: "quiet borders"},
				{Name: "border.focus", Hex: "#22d3ee", Usage: "focused borders"},
				{Name: "accent", Hex: "#a78bfa", Usage: "agent accent"},
				{Name: "success", Hex: "#22c55e", Usage: "ok state"},
				{Name: "warning", Hex: "#eab308", Usage: "warn state"},
				{Name: "danger", Hex: "#f43f5e", Usage: "error state"},
				{Name: "diff.add", Hex: "#14532d", Usage: "added lines"},
				{Name: "diff.remove", Hex: "#881337", Usage: "removed lines"},
			},
		},
		Light: paletteScheme{
			Name:       "slate",
			Mode:       "light",
			Background: paletteColor{Name: "bg.default", Hex: "#f8fafc", Usage: "app background"},
			Colors: []paletteColor{
				{Name: "bg.panel", Hex: "#ffffff", Usage: "panels"},
				{Name: "bg.elevated", Hex: "#e2e8f0", Usage: "active blocks"},
				{Name: "fg.default", Hex: "#0f172a", Usage: "main text"},
				{Name: "fg.muted", Hex: "#475569", Usage: "metadata"},
				{Name: "border.default", Hex: "#cbd5e1", Usage: "quiet borders"},
				{Name: "border.focus", Hex: "#0891b2", Usage: "focused borders"},
				{Name: "accent", Hex: "#7c3aed", Usage: "agent accent"},
				{Name: "success", Hex: "#15803d", Usage: "ok state"},
				{Name: "warning", Hex: "#a16207", Usage: "warn state"},
				{Name: "danger", Hex: "#be123c", Usage: "error state"},
				{Name: "diff.add", Hex: "#dcfce7", Usage: "added lines"},
				{Name: "diff.remove", Hex: "#ffe4e6", Usage: "removed lines"},
			},
		},
	},
}

func App() *paletteApp {
	return &paletteApp{theme: tui.NewState(0), mode: tui.NewState(0)}
}

func (a *paletteApp) KeyMap() tui.KeyMap {
	return tui.KeyMap{
		tui.On(tui.KeyEscape, func(ke tui.KeyEvent) { ke.App().Stop() }),
		tui.On(tui.Rune('q'), func(ke tui.KeyEvent) { ke.App().Stop() }),
		tui.On(tui.Rune('c').Ctrl(), func(ke tui.KeyEvent) { ke.App().Stop() }),
		tui.On(tui.Rune('t'), func(ke tui.KeyEvent) { a.nextTheme() }),
		tui.On(tui.Rune('m'), func(ke tui.KeyEvent) { a.nextMode() }),
	}
}

func (a *paletteApp) nextTheme() {
	a.theme.Update(func(v int) int { return (v + 1) % len(paletteThemes) })
}

func (a *paletteApp) nextMode() {
	a.mode.Update(func(v int) int { return (v + 1) % 2 })
}

func (a *paletteApp) scheme() paletteScheme {
	theme := paletteThemes[a.theme.Get()]
	if a.mode.Get() == 1 {
		return theme.Light
	}
	return theme.Dark
}

func colorStyle(hex string) tui.Style {
	c, err := tui.HexColor(hex)
	if err != nil {
		return tui.NewStyle().Foreground(tui.Magenta)
	}
	return tui.NewStyle().Foreground(c)
}

func bgStyle(hex string) tui.Style {
	c, err := tui.HexColor(hex)
	if err != nil {
		return tui.NewStyle().Background(tui.Magenta)
	}
	return tui.NewStyle().Background(c)
}

func readableStyle(hex string) tui.Style {
	c, err := tui.HexColor(hex)
	if err != nil {
		return tui.NewStyle().Foreground(tui.White)
	}
	if c.Luminance() >= 0.25 {
		return tui.NewStyle().Foreground(tui.Black).Background(c)
	}
	return tui.NewStyle().Foreground(tui.White).Background(c)
}

func readableBoldStyle(hex string) tui.Style {
	return readableStyle(hex).Bold()
}

func borderOnStyle(borderHex string, bgHex string) tui.Style {
	border, err := tui.HexColor(borderHex)
	if err != nil {
		border = tui.Magenta
	}
	bg, err := tui.HexColor(bgHex)
	if err != nil {
		bg = tui.Black
	}
	return tui.NewStyle().Foreground(border).Background(bg)
}

templ Swatch(c paletteColor, scheme paletteScheme) {
	<div widthPercent={16.0}>
		<div class="border-single p-1 flex-col gap-1 w-full" textStyle={readableStyle(c.Hex)} borderStyle={borderOnStyle(c.Hex, scheme.Background.Hex)} background={bgStyle(c.Hex)}>
			<span textStyle={readableBoldStyle(c.Hex)}>{c.Name}</span>
			<span textStyle={readableStyle(c.Hex)}>{c.Hex}</span>
			<span textStyle={readableStyle(c.Hex)}>{c.Usage}</span>
		</div>
	</div>
}

func paletteRows(colors []paletteColor) [][]paletteColor {
	const columns = 6
	rows := make([][]paletteColor, 0, (len(colors)+columns-1)/columns)
	for i := 0; i < len(colors); i += columns {
		end := i + columns
		if end > len(colors) {
			end = len(colors)
		}
		rows = append(rows, colors[i:end])
	}
	return rows
}

func emptySlots(row []paletteColor) []int {
	return make([]int, 6-len(row))
}

templ (a *paletteApp) Render() {
	scheme := a.scheme()
	<div class="flex-col w-full h-full border-single p-1 gap-1" textStyle={colorStyle(scheme.Color("fg.default").Hex)} borderStyle={borderOnStyle(scheme.Color("border.default").Hex, scheme.Background.Hex)} background={bgStyle(scheme.Background.Hex)}>
		<div class="flex justify-between shrink-0 px-1">
			<span class="font-bold">{fmt.Sprintf("agent palette story / %s / %s", scheme.Name, scheme.Mode)}</span>
			<span>{fmt.Sprintf("%s %s", scheme.Background.Name, scheme.Background.Hex)}</span>
		</div>

		<div class="flex justify-end shrink-0 px-1">
			<button class="border-single px-1 focusable" onActivate={a.nextTheme}>next theme</button>
		</div>

		<div class="flex-col gap-1 grow">
			for _, row := range paletteRows(scheme.Colors) {
				<div class="flex justify-between shrink-0 w-full">
					for _, color := range row {
						@Swatch(color, scheme)
					}
					for _, _ := range emptySlots(row) {
						<div widthPercent={16.0}></div>
					}
				</div>
			}
		</div>

		<div class="flex justify-between shrink-0 px-1">
			<span>t next theme | m dark/light | q / esc / ctrl+c quit</span>
			<span>{fmt.Sprintf("%d colors", len(scheme.Colors))}</span>
		</div>
	</div>
}
