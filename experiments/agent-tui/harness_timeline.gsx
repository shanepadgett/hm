package main

import (
	"fmt"
	"strings"

	tui "github.com/grindlemire/go-tui"
)

// Timeline components: user cards, live tool activity, collapsed tool
// groups, streamed replies, and the empty-state welcome.

const (
	liveToolWindow = 4
	promptMarker   = "➜"
)

func liveWindow(tools []toolCall, n int) []toolCall {
	if len(tools) <= n {
		return tools
	}
	return tools[len(tools)-n:]
}

func groupArrow(expanded bool) string {
	if expanded {
		return "▾"
	}
	return "▸"
}

func toolGlyph(tc toolCall, spinner int) string {
	switch tc.Status {
	case toolRunning:
		return hSpinner(spinner)
	case toolFailed:
		return "✗"
	default:
		return "✓"
	}
}

func toolGlyphStyle(s paletteScheme, tc toolCall) tui.Style {
	switch tc.Status {
	case toolRunning:
		return tokenStyle(s, "accent")
	case toolFailed:
		return tokenStyle(s, "danger")
	default:
		return tokenStyle(s, "success")
	}
}

func toolMeta(tc toolCall) string {
	if tc.Status == toolRunning {
		return ""
	}
	return "· " + tc.Result + " · " + formatDurationShort(tc.Elapsed)
}

func replyText(t *agentTurn) string {
	if t.Status == turnStreaming {
		return t.Reply + "▍"
	}
	return t.Reply
}

func shimmerChars(text string) []string {
	return strings.Split(text, "")
}

func diffText(dl diffLine) string {
	text := strings.ReplaceAll(dl.Text, "\t", "  ")
	switch dl.Kind {
	case 1:
		return "+ " + text
	case -1:
		return "− " + text
	default:
		return "  " + text
	}
}

templ HarnessUserCard(s paletteScheme, text string) {
	<div class="flex shrink-0 gap-1 p-1" background={elevatedStyle(s)}>
		<span textStyle={tokenStyle(s, "accent").Bold()} width={2}>{promptMarker}</span>
		<p textStyle={tokenStyle(s, "fg.default")}>{text}</p>
	</div>
}

templ HarnessAgentBlock(s paletteScheme, t *agentTurn, spinner int, phase float64) {
	<div class="flex-col shrink-0 gap-1 pl-2">
		if t.Status == turnThinking {
			<div class="flex gap-1">
				<span textStyle={tokenStyle(s, "accent")}>{hSpinner(spinner)}</span>
				@HarnessShimmerText(s, "thinking…", phase)
			</div>
		}
		if len(t.Tools) > 0 {
			if t.active() {
				@HarnessLiveTools(s, t, spinner)
			} else {
				@HarnessToolGroup(s, t, spinner)
			}
		}
		if t.Reply != "" {
			<div class="flex-col">
				<span textStyle={tokenStyle(s, "accent").Bold()}>hm</span>
				<p textStyle={tokenStyle(s, "fg.default")}>{replyText(t)}</p>
			</div>
		}
		if t.Status == turnInterrupted {
			<span textStyle={tokenStyle(s, "danger")}>◼ interrupted</span>
		}
	</div>
}

templ HarnessShimmerText(s paletteScheme, text string, phase float64) {
	<div class="flex">
		for i, ch := range shimmerChars(text) {
			<span textStyle={hShimmer(s, i, phase)}>{ch}</span>
		}
	</div>
}

templ HarnessLiveTools(s paletteScheme, t *agentTurn, spinner int) {
	<div class="flex-col">
		if len(t.Tools) > liveToolWindow {
			<span textStyle={tokenStyle(s, "fg.muted")}>{fmt.Sprintf("  ⋮ %d earlier actions", len(t.Tools)-liveToolWindow)}</span>
		}
		for _, tc := range liveWindow(t.Tools, liveToolWindow) {
			@HarnessToolLine(s, tc, spinner)
		}
	</div>
}

templ HarnessToolGroup(s paletteScheme, t *agentTurn, spinner int) {
	groupRef := t.GroupRef
	<div class="flex-col">
		<div class="flex gap-1" ref={groupRef}>
			<span textStyle={tokenStyle(s, "fg.muted")}>{groupArrow(t.Expanded)}</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>{t.summary()}</span>
		</div>
		if t.Expanded {
			<div class="flex-col pl-2">
				for _, tc := range t.Tools {
					@HarnessToolLine(s, tc, spinner)
					if len(tc.Diff) > 0 {
						@HarnessDiff(s, tc.Diff)
					}
				}
			</div>
		}
	</div>
}

templ HarnessToolLine(s paletteScheme, tc toolCall, spinner int) {
	<div class="flex gap-1">
		<span textStyle={toolGlyphStyle(s, tc)}>{toolGlyph(tc, spinner)}</span>
		<span textStyle={tokenStyle(s, hToolToken(tc.Kind)).Bold()} width={6}>{string(tc.Kind)}</span>
		<span textStyle={tokenStyle(s, "fg.default")}>{tc.Detail}</span>
		if toolMeta(tc) != "" {
			<span textStyle={tokenStyle(s, "fg.muted")}>{toolMeta(tc)}</span>
		}
	</div>
}

templ HarnessDiff(s paletteScheme, lines []diffLine) {
	<div class="flex-col pl-4">
		<div class="flex-col px-1" background={elevatedStyle(s)}>
			for _, dl := range lines {
				@HarnessDiffLine(s, dl)
			}
		</div>
	</div>
}

templ HarnessDiffLine(s paletteScheme, dl diffLine) {
	if dl.Kind == 1 {
		<span textStyle={colorStyle(s.Color("fg.default").Hex)} background={bgStyle(s.Color("diff.add").Hex)}>{diffText(dl)}</span>
	} else if dl.Kind == -1 {
		<span textStyle={colorStyle(s.Color("fg.default").Hex)} background={bgStyle(s.Color("diff.remove").Hex)}>{diffText(dl)}</span>
	} else {
		<span textStyle={tokenStyle(s, "fg.muted")}>{diffText(dl)}</span>
	}
}

templ HarnessWelcome(s paletteScheme, height int) {
	<div class="flex-col items-center justify-center shrink-0" height={height}>
		<div class="flex-col p-2 gap-1" width={62} background={panelStyle(s)}>
			<div class="flex gap-2">
				<span textStyle={tokenStyle(s, "accent").Bold()}>◆ hm</span>
				<span textStyle={tokenStyle(s, "fg.muted")}>a calm, full-screen agentic harness</span>
			</div>
			<br />
			<span textStyle={tokenStyle(s, "fg.default")}>type below and press enter — the agent loop is simulated</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>tool runs collapse when a turn finishes</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>click a summary (or ctrl+e) to expand it</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>ctrl+o session panel · /help for everything else</span>
		</div>
	</div>
}
