package main

import (
	"time"

	tui "github.com/grindlemire/go-tui"
)

type agentLayoutApp struct {
	drawerOpen     *tui.State[bool]
	drawerProgress *tui.State[float64]
}

func AgentLayout() *agentLayoutApp {
	return &agentLayoutApp{
		drawerOpen:     tui.NewState(true),
		drawerProgress: tui.NewState(1.0),
	}
}

func (a *agentLayoutApp) KeyMap() tui.KeyMap {
	return tui.KeyMap{
		tui.On(tui.KeyEscape, func(ke tui.KeyEvent) { ke.App().Stop() }),
		tui.On(tui.Rune('q'), func(ke tui.KeyEvent) { ke.App().Stop() }),
		tui.On(tui.Rune('c').Ctrl(), func(ke tui.KeyEvent) { ke.App().Stop() }),
		tui.On(tui.Rune('d'), func(ke tui.KeyEvent) { a.toggleDrawer() }),
	}
}

func (a *agentLayoutApp) Watchers() []tui.Watcher {
	return []tui.Watcher{
		tui.OnTimer(16*time.Millisecond, a.animateDrawer),
	}
}

func (a *agentLayoutApp) toggleDrawer() {
	a.drawerOpen.Update(func(v bool) bool { return !v })
}

func (a *agentLayoutApp) animateDrawer() {
	target := 0.0
	if a.drawerOpen.Get() {
		target = 1.0
	}
	a.drawerProgress.Update(func(v float64) float64 {
		const step = 0.08
		if v < target {
			v += step
			if v > target {
				return target
			}
			return v
		}
		if v > target {
			v -= step
			if v < target {
				return target
			}
			return v
		}
		return v
	})
}

func (a *agentLayoutApp) drawerWidthPercent() float64 {
	return 24.0 * easeOutCubic(a.drawerProgress.Get())
}

func easeOutCubic(t float64) float64 {
	inverse := 1 - t
	return 1 - inverse*inverse*inverse
}

func agentLayoutScheme() paletteScheme {
	for _, theme := range paletteThemes {
		if theme.Name == "grove" {
			return theme.Dark
		}
	}
	return paletteThemes[0].Dark
}

func tokenStyle(s paletteScheme, name string) tui.Style {
	return colorStyle(s.Color(name).Hex)
}

func panelStyle(s paletteScheme) tui.Style {
	return bgStyle(s.Color("bg.panel").Hex)
}

func elevatedStyle(s paletteScheme) tui.Style {
	return bgStyle(s.Color("bg.elevated").Hex)
}

func borderStyle(s paletteScheme) tui.Style {
	return borderOnStyle(s.Color("border.default").Hex, s.Background.Hex)
}

templ AgentHeader(s paletteScheme) {
	<div class="flex justify-between shrink-0 px-1" background={bgStyle(s.Background.Hex)}>
		<div class="flex gap-2">
			<span textStyle={tokenStyle(s, "accent").Bold()}>hm agent</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>grove / dark layout sketch</span>
		</div>
		<div class="flex gap-2">
			<span textStyle={tokenStyle(s, "success")}>● ready</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>d drawer / q quit</span>
		</div>
	</div>
}

templ AgentTimeline(s paletteScheme) {
	<div class="flex-col grow border-single p-1 gap-1" borderStyle={borderStyle(s)} background={panelStyle(s)}>
		<span textStyle={tokenStyle(s, "fg.muted")}>conversation</span>
		<div class="flex-col gap-1 p-1" background={elevatedStyle(s)}>
			<span textStyle={tokenStyle(s, "fg.default").Bold()}>You</span>
			<span textStyle={tokenStyle(s, "fg.default")}>Can you inspect the failing tests and patch the smallest fix?</span>
		</div>
		<div class="flex-col gap-1 p-1" background={bgStyle(s.Background.Hex)}>
			<span textStyle={tokenStyle(s, "accent").Bold()}>Rok</span>
			<span textStyle={tokenStyle(s, "fg.default")}>Reading failure path. No broad rewrite.</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>tool: grep tests → read target file</span>
		</div>
		<div class="flex-col gap-1 p-1" background={elevatedStyle(s)}>
			<span textStyle={tokenStyle(s, "warning").Bold()}>pending command</span>
			<span textStyle={tokenStyle(s, "fg.default")}>go test ./...</span>
		</div>
	</div>
}

templ AgentEditor(s paletteScheme) {
	<div class="flex-col grow border-single p-1 gap-1" borderStyle={borderStyle(s)} background={panelStyle(s)}>
		<div class="flex justify-between">
			<span textStyle={tokenStyle(s, "fg.muted")}>editor preview</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>experiments/agent-tui/layout.gsx</span>
		</div>
		<div class="flex-col p-1 grow" background={bgStyle(s.Background.Hex)}>
			<span textStyle={tokenStyle(s, "fg.muted")}>  1 package main</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>  2</span>
			<span textStyle={tokenStyle(s, "success")}>+ 3 templ AgentLayout()</span>
			<span textStyle={tokenStyle(s, "danger")}>- 4 no fake chrome</span>
			<span textStyle={tokenStyle(s, "fg.default")}>  5 keep layout boring first</span>
		</div>
	</div>
}

templ AgentDrawer(s paletteScheme, width float64) {
	<div class="flex-col h-full p-1 gap-1" widthPercent={width} background={panelStyle(s)}>
		<span textStyle={tokenStyle(s, "fg.default").Bold()}>context</span>
		<span textStyle={tokenStyle(s, "fg.muted")}>repo</span>
		<span textStyle={tokenStyle(s, "fg.default")}>hm</span>
		<span textStyle={tokenStyle(s, "fg.muted")}>branch</span>
		<span textStyle={tokenStyle(s, "fg.default")}>layout-sketch</span>
		<span textStyle={tokenStyle(s, "fg.muted")}>active files</span>
		<span textStyle={tokenStyle(s, "accent")}>layout.gsx</span>
		<span textStyle={tokenStyle(s, "accent")}>app.gsx</span>
		<div class="border-single p-1 flex-col gap-1" borderStyle={borderOnStyle(s.Color("border.focus").Hex, s.Color("bg.panel").Hex)} background={panelStyle(s)}>
			<span textStyle={tokenStyle(s, "border.focus").Bold()}>next primitive</span>
			<span textStyle={tokenStyle(s, "fg.default")}>animated drawer</span>
		</div>
	</div>
}

templ AgentInput(s paletteScheme) {
	<div class="flex shrink-0 border-single p-1" borderStyle={borderStyle(s)} background={panelStyle(s)}>
		<span textStyle={tokenStyle(s, "fg.muted")}>› </span>
		<span textStyle={tokenStyle(s, "fg.default")}>ask agent...</span>
	</div>
}

templ (a *agentLayoutApp) Render() {
	s := agentLayoutScheme()
	<div class="flex-col w-full h-full gap-1 p-1" background={bgStyle(s.Background.Hex)}>
		@AgentHeader(s)
		<div class="flex grow gap-1">
			<div class="flex-col grow gap-1">
				<div class="flex grow gap-1">
					@AgentTimeline(s)
					@AgentEditor(s)
				</div>
				@AgentInput(s)
			</div>
			if a.drawerWidthPercent() > 0 {
				@AgentDrawer(s, a.drawerWidthPercent())
			}
		</div>
	</div>
}
