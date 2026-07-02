package main

import (
	"fmt"
	"strings"
	"time"

	tui "github.com/grindlemire/go-tui"
)

// harnessApp is the full-screen agentic harness story: a conversation
// timeline with collapsible tool activity, a bottom composer, an animated
// session drawer, and a simulated agent loop behind it all.
type harnessApp struct {
	app *tui.App

	rev            *tui.State[int]
	input          *tui.State[string]
	drawerOpen     *tui.State[bool]
	drawerProgress *tui.State[float64]
	helpOpen       *tui.State[bool]
	scrollY        *tui.State[int]
	scrollbarShown *tui.State[bool]
	spinner        *tui.State[int]
	phase          *tui.State[float64]
	comboIdx       *tui.State[int]

	timeline *tui.Ref
	composer *tui.Ref

	turns          []*agentTurn
	stats          *sessionStats
	events         chan simEvent
	cancel         chan struct{}
	seq            int
	running        bool
	sticky         bool
	notice         string
	frame          int
	scrollbarUntil time.Time
}

func Harness() *harnessApp {
	combo := 0
	for i, theme := range paletteThemes {
		if theme.Name == "grove" {
			combo = i
		}
	}
	return &harnessApp{
		rev:            tui.NewState(0),
		input:          tui.NewState(""),
		drawerOpen:     tui.NewState(true),
		drawerProgress: tui.NewState(1.0),
		helpOpen:       tui.NewState(false),
		scrollY:        tui.NewState(0),
		scrollbarShown: tui.NewState(false),
		spinner:        tui.NewState(0),
		phase:          tui.NewState(0.0),
		comboIdx:       tui.NewState(combo),
		timeline:       tui.NewRef(),
		composer:       tui.NewRef(),
		stats:          newSessionStats(),
		events:         make(chan simEvent, 256),
		sticky:         true,
	}
}

// --- theme ---

func (h *harnessApp) scheme() paletteScheme {
	idx := h.comboIdx.Get()
	theme := paletteThemes[idx%len(paletteThemes)]
	if idx >= len(paletteThemes) {
		return theme.Light
	}
	return theme.Dark
}

func (h *harnessApp) themeLabel() string {
	s := h.scheme()
	return s.Name + " · " + s.Mode
}

// --- keys ---

func (h *harnessApp) KeyMap() tui.KeyMap {
	return tui.KeyMap{
		tui.On(tui.Rune('c').Ctrl(), func(ke tui.KeyEvent) { ke.App().Stop() }),
		tui.On(tui.KeyEscape, func(ke tui.KeyEvent) { h.interrupt() }),
		tui.On(tui.Rune('o').Ctrl(), func(ke tui.KeyEvent) { h.toggleDrawer() }),
		tui.On(tui.Rune('e').Ctrl(), func(ke tui.KeyEvent) { h.toggleLastTurn() }),
		tui.On(tui.Rune('g').Ctrl(), func(ke tui.KeyEvent) { h.helpOpen.Set(true) }),
		tui.On(tui.KeyPageUp, func(ke tui.KeyEvent) { h.scrollBy(-8) }),
		tui.On(tui.KeyPageDown, func(ke tui.KeyEvent) { h.scrollBy(8) }),
		// When nothing is focused (e.g. after esc blurred the composer),
		// typing should land back in the composer instead of going nowhere.
		tui.On(tui.AnyRune, func(ke tui.KeyEvent) {
			if ke.App().Focused() != nil {
				return
			}
			h.input.Update(func(v string) string { return v + string(ke.Rune) })
			h.focusComposer()
		}),
		tui.On(tui.KeyEnter, func(ke tui.KeyEvent) {
			if ke.App().Focused() != nil {
				return
			}
			h.focusComposer()
		}),
	}
}

func (h *harnessApp) focusComposer() {
	if el := h.composer.El(); el != nil {
		el.Focus()
	}
}

func (h *harnessApp) HandleMouse(me tui.MouseEvent) bool {
	switch me.Button {
	case tui.MouseWheelUp:
		h.scrollBy(-1)
		return true
	case tui.MouseWheelDown:
		h.scrollBy(1)
		return true
	case tui.MouseLeft:
		if me.Action != tui.MousePress {
			return false
		}
		for _, t := range h.turns {
			el := t.GroupRef.El()
			if el != nil && el.ContainsPoint(me.X, me.Y) {
				t.Expanded = !t.Expanded
				h.bump()
				return true
			}
		}
	}
	return false
}

// --- watchers ---

func (h *harnessApp) Watchers() []tui.Watcher {
	return []tui.Watcher{
		tui.OnTimer(16*time.Millisecond, h.animate),
		tui.Watch(h.events, h.onSimEvent),
		tui.OnChange(h.rev, h.autoScroll),
	}
}

func (h *harnessApp) animate() {
	h.frame++
	h.hideIdleScrollbar()
	h.animateDrawerPanel()
	last := h.lastTurn()
	if last == nil || !last.active() {
		return
	}
	if h.frame%4 == 0 {
		h.spinner.Update(func(v int) int { return v + 1 })
	}
	if last.Status == turnThinking && h.frame%2 == 0 {
		h.phase.Update(func(v float64) float64 { return v + 0.16 })
	}
}

func (h *harnessApp) animateDrawerPanel() {
	target := 0.0
	if h.drawerOpen.Get() {
		target = 1.0
	}
	current := h.drawerProgress.Get()
	if current == target {
		return
	}
	h.drawerProgress.Update(func(v float64) float64 {
		const step = 0.09
		if v < target {
			v += step
			if v > target {
				return target
			}
			return v
		}
		v -= step
		if v < target {
			return target
		}
		return v
	})
}

func (h *harnessApp) drawerWidth() float64 {
	return 30.0 * easeOutCubic(h.drawerProgress.Get())
}

func (h *harnessApp) toggleDrawer() {
	h.drawerOpen.Update(func(v bool) bool { return !v })
}

// --- scrolling ---

const scrollbarHold = 900 * time.Millisecond

func (h *harnessApp) showScrollbar() {
	h.scrollbarUntil = time.Now().Add(scrollbarHold)
	if !h.scrollbarShown.Get() {
		h.scrollbarShown.Set(true)
	}
}

func (h *harnessApp) hideScrollbar() {
	h.scrollbarUntil = time.Time{}
	if h.scrollbarShown.Get() {
		h.scrollbarShown.Set(false)
	}
}

func (h *harnessApp) hideIdleScrollbar() {
	if !h.scrollbarShown.Get() {
		return
	}
	if el := h.timeline.El(); el != nil {
		_, maxY := el.MaxScroll()
		if maxY <= 0 {
			h.hideScrollbar()
			return
		}
	}
	if !h.scrollbarUntil.IsZero() && time.Now().After(h.scrollbarUntil) {
		h.hideScrollbar()
	}
}

func (h *harnessApp) scrollBy(delta int) {
	el := h.timeline.El()
	if el == nil {
		return
	}
	_, maxY := el.MaxScroll()
	if maxY <= 0 {
		h.hideScrollbar()
		return
	}
	h.showScrollbar()
	oldY := h.scrollY.Get()
	if oldY > maxY {
		oldY = maxY
	}
	if oldY < 0 {
		oldY = 0
	}
	newY := oldY + delta
	if newY < 0 {
		newY = 0
	}
	if newY > maxY {
		newY = maxY
	}
	h.sticky = newY >= maxY
	if newY != oldY {
		h.scrollY.Set(newY)
	}
}

func (h *harnessApp) autoScroll(_ int) {
	if !h.sticky {
		return
	}
	if el := h.timeline.El(); el != nil {
		_, maxY := el.MaxScroll()
		if maxY <= 0 {
			h.hideScrollbar()
			return
		}
		h.showScrollbar()
		h.scrollY.Set(maxY + 1)
	}
}

func (h *harnessApp) timelineScrollbarRows() []bool {
	el := h.timeline.El()
	if el == nil {
		return nil
	}

	_, maxY := el.MaxScroll()
	if maxY <= 0 {
		return nil
	}

	_, viewportH := el.ViewportSize()
	_, contentH := el.ContentSize()
	trackH := el.Rect().Height
	if viewportH <= 0 || contentH <= viewportH || trackH <= 0 {
		return nil
	}

	thumbH := trackH * viewportH / contentH
	if thumbH < 1 {
		thumbH = 1
	}
	if thumbH > trackH {
		thumbH = trackH
	}

	y := h.scrollY.Get()
	if y < 0 {
		y = 0
	}
	if y > maxY {
		y = maxY
	}
	thumbTop := y * (trackH - thumbH) / maxY

	rows := make([]bool, trackH)
	for i := 0; i < thumbH; i++ {
		rows[thumbTop+i] = true
	}
	return rows
}

// --- simulated agent loop ---

func (h *harnessApp) bump() {
	h.rev.Update(func(v int) int { return v + 1 })
}

func (h *harnessApp) lastTurn() *agentTurn {
	if len(h.turns) == 0 {
		return nil
	}
	return h.turns[len(h.turns)-1]
}

func (h *harnessApp) submitPrompt(text string) {
	text = strings.TrimSpace(text)
	if text == "" {
		return
	}
	if strings.HasPrefix(text, "/") {
		h.input.Set("")
		h.runCommand(text)
		return
	}
	if h.running {
		h.notice = "the agent is still working — esc to interrupt it first"
		h.bump()
		return
	}

	h.input.Set("")
	h.notice = ""
	h.sticky = true
	h.seq++
	h.running = true
	h.cancel = make(chan struct{})

	turn := &agentTurn{
		Prompt:    text,
		Status:    turnThinking,
		StartedAt: time.Now(),
		TokensIn:  32 + len(text)/4,
		GroupRef:  tui.NewRef(),
	}
	h.turns = append(h.turns, turn)
	h.stats.Turns++
	h.stats.TokensIn += turn.TokensIn
	h.autoScroll(0)

	go runHarnessTurn(h.seq, h.events, h.cancel, h.app.StopCh())
	h.bump()
}

func (h *harnessApp) interrupt() {
	if !h.running {
		return
	}
	close(h.cancel)
	h.running = false
	if t := h.lastTurn(); t != nil && t.active() {
		t.Status = turnInterrupted
		t.Elapsed = time.Since(t.StartedAt)
	}
	h.notice = "turn interrupted"
	h.focusComposer()
	h.bump()
}

func (h *harnessApp) onSimEvent(ev simEvent) {
	if !h.running || ev.Seq != h.seq {
		return
	}
	t := h.lastTurn()
	if t == nil {
		return
	}
	switch ev.Kind {
	case simToolStart:
		t.Status = turnWorking
		t.Tools = append(t.Tools, ev.Tool)
	case simToolEnd:
		if len(t.Tools) > 0 {
			t.Tools[len(t.Tools)-1] = ev.Tool
		}
		h.recordTool(t, ev.Tool)
	case simReplyStart:
		t.Status = turnStreaming
	case simReplyDelta:
		t.Reply += ev.Delta
		t.TokensOut++
		h.stats.TokensOut++
	case simTurnDone:
		t.Status = turnDone
		t.Elapsed = time.Since(t.StartedAt)
		h.running = false
	}
	h.bump()
}

func (h *harnessApp) recordTool(t *agentTurn, tc toolCall) {
	h.stats.ToolCalls++
	h.stats.ToolCounts[tc.Kind]++
	tokens := 90 + len(tc.Detail) + len(tc.Result)
	t.TokensIn += tokens
	h.stats.TokensIn += tokens

	switch tc.Kind {
	case toolRead:
		h.stats.touch(tc.Detail, false)
	case toolEdit, toolWrite:
		h.stats.touch(tc.Detail, true)
		added, removed := diffCounts(tc.Diff)
		h.stats.LinesAdded += added
		h.stats.LinesRemoved += removed
	}
}

func (h *harnessApp) toggleLastTurn() {
	for i := len(h.turns) - 1; i >= 0; i-- {
		if len(h.turns[i].Tools) > 0 && !h.turns[i].active() {
			h.turns[i].Expanded = !h.turns[i].Expanded
			h.bump()
			return
		}
	}
}

// --- slash commands ---

func (h *harnessApp) runCommand(text string) {
	switch strings.Fields(text)[0] {
	case "/help":
		h.helpOpen.Set(true)
	case "/clear":
		if h.running {
			h.interrupt()
		}
		h.turns = nil
		h.stats = newSessionStats()
		h.notice = "conversation cleared"
		h.scrollY.Set(0)
		h.sticky = true
	case "/panel", "/drawer":
		h.toggleDrawer()
	case "/theme":
		h.comboIdx.Update(func(v int) int { return (v + 1) % (len(paletteThemes) * 2) })
		h.notice = "theme: " + h.themeLabel()
	case "/quit", "/exit":
		h.app.Stop()
		return
	default:
		h.notice = "unknown command — try /help"
	}
	h.bump()
}

// --- status line ---

func (h *harnessApp) statusToken() string {
	if t := h.lastTurn(); t != nil && t.active() {
		return "accent"
	}
	return "success"
}

func (h *harnessApp) statusGlyph() string {
	if t := h.lastTurn(); t != nil && t.active() {
		return hSpinner(h.spinner.Get())
	}
	return "●"
}

func (h *harnessApp) statusText() string {
	t := h.lastTurn()
	if t == nil || !t.active() {
		return "ready"
	}
	elapsed := formatDurationShort(time.Since(t.StartedAt))
	switch t.Status {
	case turnThinking:
		return "thinking · " + elapsed
	case turnStreaming:
		return "responding · " + elapsed
	default:
		if len(t.Tools) > 0 {
			tc := t.Tools[len(t.Tools)-1]
			return fmt.Sprintf("%s %s · %s", tc.Kind, truncate(tc.Detail, 32), elapsed)
		}
		return "working · " + elapsed
	}
}

func (h *harnessApp) footerHint() string {
	drawerHint := "ctrl+o open sidebar"
	if h.drawerOpen.Get() {
		drawerHint = "ctrl+o close sidebar"
	}
	if h.notice != "" {
		return h.notice + " · " + drawerHint
	}
	if h.running {
		return "esc interrupt · " + drawerHint
	}
	return "enter send · ctrl+j newline · / commands · " + drawerHint + " · ctrl+g help"
}

func truncate(s string, n int) string {
	if len(s) <= n {
		return s
	}
	return s[:n-1] + "…"
}

func harnessComposerWidth(app *tui.App) int {
	w, _ := app.Size()
	w -= 5
	if w < 20 {
		w = 20
	}
	return w
}

func harnessWelcomeHeight(app *tui.App) int {
	_, h := app.Size()
	h -= 9
	if h < 8 {
		return 8
	}
	return h
}

func harnessComposerRows(text string, width int) int {
	if width < 1 {
		width = 1
	}
	rows := 0
	for _, line := range strings.Split(text, "\n") {
		cells := len([]rune(line))
		lineRows := (cells + width - 1) / width
		if lineRows < 1 {
			lineRows = 1
		}
		rows += lineRows
	}
	if rows < 1 {
		return 1
	}
	if rows > 6 {
		return 6
	}
	return rows
}

// --- render ---

templ (h *harnessApp) Render() {
	s := h.scheme()
	drawerWidth := h.drawerWidth()
	scrollbarRows := h.timelineScrollbarRows()
	<div class="flex-col w-full h-full" textStyle={tokenStyle(s, "fg.default")} background={bgStyle(s.Background.Hex)}>
		@HarnessHeader(s, h.themeLabel())
		<div class="flex grow gap-1 px-1 py-1" background={bgStyle(s.Background.Hex)}>
			<div class="flex grow" background={bgStyle(s.Background.Hex)}>
				<div
					class="flex-col grow gap-1 px-1 pb-1"
					ref={h.timeline}
					scrollable={tui.ScrollVertical}
					scrollOffset={0, h.scrollY.Get()}
					hideScrollbar={true}
					background={bgStyle(s.Background.Hex)}
				>
					if len(h.turns) == 0 {
						@HarnessWelcome(s, harnessWelcomeHeight(app))
					}
					for _, t := range h.turns {
						@HarnessUserCard(s, t.Prompt)
						@HarnessAgentBlock(s, t, h.spinner.Get(), h.phase.Get())
					}
				</div>
				if len(scrollbarRows) > 0 {
					@HarnessScrollbar(s, scrollbarRows, h.scrollbarShown.Get())
				}
			</div>
			if drawerWidth > 0 {
				@HarnessDrawer(s, h.stats, drawerWidth, h.themeLabel())
			}
		</div>
		<div class="shrink-0 px-1" textStyle={borderOnStyle(s.Color("border.default").Hex, s.Background.Hex)} background={bgStyle(s.Background.Hex)}>
			<hr textStyle={borderOnStyle(s.Color("border.default").Hex, s.Background.Hex)} background={bgStyle(s.Background.Hex)} />
		</div>
		<div class="flex shrink-0 gap-1 px-1 py-1 items-start" background={bgStyle(s.Background.Hex)}>
			<span textStyle={tokenStyle(s, "accent").Bold()} width={2}>{promptMarker}</span>
			<textarea
				ref={h.composer}
				value={h.input}
				placeholder="Ask the agent anything — / for commands"
				width={harnessComposerWidth(app)}
				maxHeight={6}
				textStyle={tokenStyle(s, "fg.default")}
				placeholderStyle={tokenStyle(s, "fg.muted")}
				onSubmit={h.submitPrompt}
				autoFocus={true}
			/>
		</div>
		@HarnessFooter(s, h.statusToken(), h.statusGlyph(), h.statusText(), h.footerHint(), h.stats)
		<modal open={h.helpOpen} class="justify-center items-center">
			@HarnessHelpBody(s)
		</modal>
	</div>
}

templ HarnessScrollbar(s paletteScheme, rows []bool, shown bool) {
	<div class="flex-col shrink-0" width={1} background={bgStyle(s.Background.Hex)}>
		for _, thumb := range rows {
			if !shown {
				<span textStyle={borderOnStyle(s.Background.Hex, s.Background.Hex)}>{" "}</span>
			} else if thumb {
				<span textStyle={borderOnStyle(s.Color("accent").Hex, s.Background.Hex)}>█</span>
			} else {
				<span textStyle={borderOnStyle(s.Color("border.default").Hex, s.Background.Hex)}>│</span>
			}
		}
	</div>
}

templ HarnessHeader(s paletteScheme, themeLabel string) {
	<div class="flex justify-between shrink-0 px-2" background={panelStyle(s)}>
		<div class="flex gap-2">
			<span textStyle={tokenStyle(s, "accent").Bold()}>◆ hm</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>agentic harness</span>
		</div>
		<div class="flex gap-2">
			<span textStyle={tokenStyle(s, "fg.muted")}>claude-fable-5</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>{themeLabel}</span>
		</div>
	</div>
}

templ HarnessFooter(s paletteScheme, token string, glyph string, status string, hint string, stats *sessionStats) {
	<div class="flex justify-between shrink-0 px-2" background={panelStyle(s)}>
		<div class="flex gap-2">
			<span textStyle={tokenStyle(s, token)}>{glyph + " " + status}</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>{hint}</span>
		</div>
		<div class="flex gap-2">
			<span textStyle={tokenStyle(s, hGaugeToken(stats.contextPct()))}>{"ctx " + hGauge(stats.contextPct(), 8)}</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>{fmt.Sprintf("%.0f%%", stats.contextPct()*100)}</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>{formatTokens(stats.TokensIn+stats.TokensOut) + " tok"}</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>{fmt.Sprintf("$%.2f", stats.cost())}</span>
		</div>
	</div>
}
