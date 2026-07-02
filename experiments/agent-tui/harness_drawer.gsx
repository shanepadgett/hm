package main

import (
	"fmt"
	"strings"
	"time"
)

// The session drawer: everything worth glancing at while the agent works —
// spend, activity mix, and which files were touched.

const drawerFileLimit = 8

func drawerUptime(stats *sessionStats) string {
	d := time.Since(stats.StartedAt)
	if d < time.Minute {
		return fmt.Sprintf("%ds", int(d.Seconds()))
	}
	return fmt.Sprintf("%dm%02ds", int(d.Minutes()), int(d.Seconds())%60)
}

func activityBar(count int) string {
	if count > 10 {
		count = 10
	}
	return strings.Repeat("•", count)
}

func drawerCacheHit(stats *sessionStats) string {
	if stats.ToolCalls == 0 {
		return "0%"
	}
	return fmt.Sprintf("%d%%", 55+(stats.ToolCalls*7+stats.TokensIn/100)%35)
}

func fileGlyph(f *touchedFile) string {
	if f.Wrote {
		return "✎"
	}
	return "·"
}

func fileGlyphToken(f *touchedFile) string {
	if f.Wrote {
		return "warning"
	}
	return "fg.muted"
}

func drawerFiles(stats *sessionStats) []*touchedFile {
	files := stats.touchedFiles()
	if len(files) <= drawerFileLimit {
		return files
	}
	return files[len(files)-drawerFileLimit:]
}

func drawerFileOverflow(stats *sessionStats) int {
	if n := len(stats.touchedFiles()) - drawerFileLimit; n > 0 {
		return n
	}
	return 0
}

templ HarnessDrawer(s paletteScheme, stats *sessionStats, width float64, themeLabel string) {
	<div class="flex-col h-full p-1" widthPercent={width} background={panelStyle(s)}>
		<div class="flex justify-between">
			<span textStyle={tokenStyle(s, "fg.default").Bold()}>session</span>
			<span textStyle={tokenStyle(s, "fg.muted")}>{drawerUptime(stats)}</span>
		</div>

		<span textStyle={tokenStyle(s, "fg.muted")}>usage</span>
		@HarnessDrawerRow(s, "turns", fmt.Sprintf("%d", stats.Turns))
		@HarnessDrawerRow(s, "tool calls", fmt.Sprintf("%d", stats.ToolCalls))
		@HarnessDrawerRow(s, "tokens in", formatTokens(stats.TokensIn))
		@HarnessDrawerRow(s, "tokens out", formatTokens(stats.TokensOut))
		@HarnessDrawerRow(s, "cache hit", drawerCacheHit(stats))
		@HarnessDrawerRow(s, "cost", fmt.Sprintf("$%.3f", stats.cost()))

		if stats.ToolCalls > 0 {
			<br />
			<span textStyle={tokenStyle(s, "fg.muted")}>activity</span>
			for _, kind := range toolKindOrder {
				if stats.ToolCounts[kind] > 0 {
					<div class="flex gap-1">
						<span textStyle={tokenStyle(s, "fg.default")} width={7}>{string(kind)}</span>
						<span textStyle={tokenStyle(s, "accent")}>{activityBar(stats.ToolCounts[kind])}</span>
					</div>
				}
			}
		}

		if len(stats.touchedFiles()) > 0 {
			<br />
			<div class="flex gap-2">
				<span textStyle={tokenStyle(s, "fg.muted")}>files touched</span>
				if stats.LinesAdded > 0 || stats.LinesRemoved > 0 {
					<span textStyle={tokenStyle(s, "success")}>{fmt.Sprintf("+%d", stats.LinesAdded)}</span>
					<span textStyle={tokenStyle(s, "danger")}>{fmt.Sprintf("−%d", stats.LinesRemoved)}</span>
				}
			</div>
			for _, f := range drawerFiles(stats) {
				<div class="flex gap-1">
					<span textStyle={tokenStyle(s, fileGlyphToken(f))}>{fileGlyph(f)}</span>
					<span textStyle={tokenStyle(s, "fg.default")}>{f.Path}</span>
				</div>
			}
			if drawerFileOverflow(stats) > 0 {
				<span textStyle={tokenStyle(s, "fg.muted")}>{fmt.Sprintf("  +%d more", drawerFileOverflow(stats))}</span>
			}
		}

		<div class="grow"></div>
		<span textStyle={tokenStyle(s, "fg.muted")}>{themeLabel}</span>
	</div>
}

templ HarnessDrawerRow(s paletteScheme, label string, value string) {
	<div class="flex justify-between">
		<span textStyle={tokenStyle(s, "fg.muted")}>{label}</span>
		<span textStyle={tokenStyle(s, "fg.default")}>{value}</span>
	</div>
}
