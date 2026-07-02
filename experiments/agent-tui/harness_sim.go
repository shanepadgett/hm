package main

import (
	"fmt"
	"math/rand/v2"
	"strings"
	"time"
)

// The harness simulates an agentic loop: after each user prompt a scripted
// goroutine emits tool-call and reply events over a channel, and the UI
// component applies them on the main event loop.

type simEventKind int

const (
	simToolStart simEventKind = iota
	simToolEnd
	simReplyStart
	simReplyDelta
	simTurnDone
)

// simEvent is one step of a simulated turn. Seq ties events to the turn that
// spawned them so late events from an interrupted turn are ignored.
type simEvent struct {
	Seq   int
	Kind  simEventKind
	Tool  toolCall
	Delta string
}

// runHarnessTurn plays a full simulated agent turn: a thinking pause, a burst
// of tool calls, then a word-by-word streamed reply. It exits early when
// cancel or stop closes.
func runHarnessTurn(seq int, out chan<- simEvent, cancel <-chan struct{}, stop <-chan struct{}) {
	wait := func(d time.Duration) bool {
		select {
		case <-time.After(d):
			return true
		case <-cancel:
			return false
		case <-stop:
			return false
		}
	}
	send := func(ev simEvent) bool {
		ev.Seq = seq
		select {
		case out <- ev:
			return true
		case <-cancel:
			return false
		case <-stop:
			return false
		}
	}

	if !wait(randDur(500, 1200)) {
		return
	}

	steps := 2 + rand.IntN(6)
	var lastFile string
	for i := 0; i < steps; i++ {
		tc := randomToolCall()
		if tc.Kind == toolRead || tc.Kind == toolEdit || tc.Kind == toolWrite {
			lastFile = tc.Detail
		}
		if !send(simEvent{Kind: simToolStart, Tool: tc}) {
			return
		}
		d := randDur(200, 900)
		if !wait(d) {
			return
		}
		if !send(simEvent{Kind: simToolEnd, Tool: finishToolCall(tc, d)}) {
			return
		}
		if !wait(randDur(60, 320)) {
			return
		}
	}

	if !send(simEvent{Kind: simReplyStart}) {
		return
	}
	for _, word := range strings.Fields(randomReply(steps, lastFile)) {
		if !send(simEvent{Kind: simReplyDelta, Delta: word + " "}) {
			return
		}
		if !wait(randDur(18, 60)) {
			return
		}
	}
	send(simEvent{Kind: simTurnDone})
}

func randDur(minMs, maxMs int) time.Duration {
	return time.Duration(minMs+rand.IntN(maxMs-minMs)) * time.Millisecond
}

// --- fake workspace content ---

var simFiles = []string{
	"cmd/hm/main.go",
	"internal/agent/loop.go",
	"internal/agent/tools.go",
	"internal/agent/prompt.go",
	"internal/session/store.go",
	"internal/session/cost.go",
	"internal/tui/timeline.gsx",
	"internal/tui/drawer.gsx",
	"pkg/diff/apply.go",
	"docs/plans/cost-reporting.md",
}

var simGreps = []string{
	`"func (a \*Agent)"`,
	`"TODO|FIXME"`,
	`"State\["`,
	`"QueueUpdate"`,
	`"context.Context"`,
	`"turnDone"`,
}

var simGlobs = []string{
	"internal/**/*.go",
	"**/*.gsx",
	"docs/plans/*.md",
	"cmd/**/*.go",
}

var simDirs = []string{
	"internal/agent",
	"internal/session",
	"internal/tui",
	"pkg/diff",
}

var simCommands = []string{
	"go test ./...",
	"go vet ./...",
	"go build ./...",
	"git status --short",
	"git diff --stat",
}

var simAddedLines = []string{
	"if turn == nil {",
	"\treturn fmt.Errorf(\"no active turn\")",
	"}",
	"tokens := usage.Input + usage.Output",
	"s.cost += float64(tokens) * rate",
	"defer close(done)",
}

var simRemovedLines = []string{
	"tokens := usage.Input",
	"s.cost += float64(tokens)",
	"// TODO: handle nil turn",
}

var simContextLines = []string{
	"func (s *Session) Record(usage Usage) {",
	"\ts.mu.Lock()",
	"\tdefer s.mu.Unlock()",
}

// toolWeights drives how often each tool shows up. Reads dominate, writes are
// rare, matching how a careful agent actually behaves.
var toolWeights = []struct {
	kind   toolKind
	weight int
}{
	{toolRead, 28},
	{toolGrep, 22},
	{toolBash, 14},
	{toolEdit, 12},
	{toolGlob, 10},
	{toolList, 8},
	{toolWrite, 6},
}

func randomToolKind() toolKind {
	total := 0
	for _, tw := range toolWeights {
		total += tw.weight
	}
	n := rand.IntN(total)
	for _, tw := range toolWeights {
		if n < tw.weight {
			return tw.kind
		}
		n -= tw.weight
	}
	return toolRead
}

func pick(items []string) string {
	return items[rand.IntN(len(items))]
}

func randomToolCall() toolCall {
	kind := randomToolKind()
	tc := toolCall{Kind: kind, Status: toolRunning}
	switch kind {
	case toolRead, toolEdit, toolWrite:
		tc.Detail = pick(simFiles)
	case toolGrep:
		tc.Detail = pick(simGreps)
	case toolGlob:
		tc.Detail = pick(simGlobs)
	case toolList:
		tc.Detail = pick(simDirs)
	case toolBash:
		tc.Detail = pick(simCommands)
	}
	return tc
}

func finishToolCall(tc toolCall, elapsed time.Duration) toolCall {
	tc.Elapsed = elapsed
	tc.Status = toolDone
	switch tc.Kind {
	case toolRead:
		tc.Result = fmt.Sprintf("%d lines", 40+rand.IntN(860))
	case toolGrep:
		tc.Result = fmt.Sprintf("%d matches in %d files", 1+rand.IntN(24), 1+rand.IntN(6))
	case toolGlob:
		tc.Result = fmt.Sprintf("%d files", 2+rand.IntN(30))
	case toolList:
		tc.Result = fmt.Sprintf("%d entries", 3+rand.IntN(14))
	case toolBash:
		if rand.IntN(6) == 0 {
			tc.Status = toolFailed
			tc.Result = "exit 1"
		} else {
			tc.Result = "exit 0"
		}
	case toolEdit:
		tc.Diff = randomDiff(false)
		added, removed := diffCounts(tc.Diff)
		tc.Result = fmt.Sprintf("+%d −%d", added, removed)
	case toolWrite:
		tc.Diff = randomDiff(true)
		added, _ := diffCounts(tc.Diff)
		tc.Result = fmt.Sprintf("created · %d lines", added)
	}
	return tc
}

func randomDiff(createOnly bool) []diffLine {
	var out []diffLine
	if !createOnly {
		out = append(out, diffLine{Kind: 0, Text: pick(simContextLines)})
		for i, n := 0, 1+rand.IntN(2); i < n; i++ {
			out = append(out, diffLine{Kind: -1, Text: pick(simRemovedLines)})
		}
	}
	for i, n := 0, 2+rand.IntN(3); i < n; i++ {
		out = append(out, diffLine{Kind: 1, Text: simAddedLines[i%len(simAddedLines)]})
	}
	if !createOnly {
		out = append(out, diffLine{Kind: 0, Text: "}"})
	}
	return out
}

func diffCounts(lines []diffLine) (added, removed int) {
	for _, dl := range lines {
		switch dl.Kind {
		case 1:
			added++
		case -1:
			removed++
		}
	}
	return added, removed
}

var simReplies = []string{
	"Traced the failure to %s — the cost accumulator only counted input tokens, so long tool-heavy turns under-reported by up to 40%%. I patched the usage math, kept the change to %d lines touched, and the full test suite passes.",
	"Done. I read through %s and the surrounding call sites before changing anything; the fix was a missing guard on the nil turn path. %d tool calls total, and go vet and the tests are clean.",
	"That refactor is in. The tricky part was %s, where the event loop assumed a single writer — I kept the public API intact and moved the mutation behind the queue. Everything builds and the %d checks I ran all pass.",
	"Short version: the bug was real but small. %s had a stale copy of the session state after interrupts, so the drawer showed frozen numbers. One guard plus a test covers it; %d actions total, nothing else touched.",
	"I looked before I leapt: mapped the callers of %s first, then made the smallest edit that fixes the report. Diff stays under ten lines. Ran the suite twice across %d tool calls — green both times.",
}

func randomReply(steps int, lastFile string) string {
	if lastFile == "" {
		lastFile = pick(simFiles)
	}
	return fmt.Sprintf(pick(simReplies), lastFile, steps)
}
