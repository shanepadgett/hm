package main

import (
	"fmt"
	"strings"
	"time"

	tui "github.com/grindlemire/go-tui"
)

// toolKind identifies one of the simulated agent tools.
type toolKind string

const (
	toolRead  toolKind = "read"
	toolGrep  toolKind = "grep"
	toolGlob  toolKind = "glob"
	toolList  toolKind = "ls"
	toolBash  toolKind = "bash"
	toolEdit  toolKind = "edit"
	toolWrite toolKind = "write"
)

// toolKindOrder gives a stable display order for summaries and the drawer.
var toolKindOrder = []toolKind{toolRead, toolGrep, toolGlob, toolList, toolBash, toolEdit, toolWrite}

type toolStatus int

const (
	toolRunning toolStatus = iota
	toolDone
	toolFailed
)

// diffLine is one row of a simulated diff preview.
type diffLine struct {
	Kind int // -1 removed, 0 context, 1 added
	Text string
}

// toolCall is a single simulated tool invocation inside a turn.
type toolCall struct {
	Kind    toolKind
	Detail  string
	Result  string
	Diff    []diffLine
	Status  toolStatus
	Elapsed time.Duration
}

type turnStatus int

const (
	turnThinking turnStatus = iota
	turnWorking
	turnStreaming
	turnDone
	turnInterrupted
)

// agentTurn is one user prompt plus everything the agent did in response.
type agentTurn struct {
	Prompt    string
	Tools     []toolCall
	Reply     string
	Status    turnStatus
	Expanded  bool
	StartedAt time.Time
	Elapsed   time.Duration
	TokensIn  int
	TokensOut int
	GroupRef  *tui.Ref
}

func (t *agentTurn) active() bool {
	return t.Status == turnThinking || t.Status == turnWorking || t.Status == turnStreaming
}

// summary renders the collapsed one-line description of a finished tool run,
// e.g. "6 actions · 3 read · 2 grep · 1 bash · 2.4s".
func (t *agentTurn) summary() string {
	counts := map[toolKind]int{}
	for _, tc := range t.Tools {
		counts[tc.Kind]++
	}
	noun := "actions"
	if len(t.Tools) == 1 {
		noun = "action"
	}
	parts := []string{fmt.Sprintf("%d %s", len(t.Tools), noun)}
	for _, k := range toolKindOrder {
		if counts[k] > 0 {
			parts = append(parts, fmt.Sprintf("%d %s", counts[k], k))
		}
	}
	if t.Elapsed > 0 {
		parts = append(parts, formatDurationShort(t.Elapsed))
	}
	return strings.Join(parts, " · ")
}

func formatDurationShort(d time.Duration) string {
	switch {
	case d < time.Second:
		return fmt.Sprintf("%dms", d.Milliseconds())
	case d < time.Minute:
		return fmt.Sprintf("%.1fs", d.Seconds())
	default:
		return fmt.Sprintf("%dm%02ds", int(d.Minutes()), int(d.Seconds())%60)
	}
}

// touchedFile tracks how the session interacted with a path.
type touchedFile struct {
	Path  string
	Read  bool
	Wrote bool
}

// sessionStats aggregates everything the drawer reports on.
type sessionStats struct {
	StartedAt    time.Time
	Turns        int
	ToolCalls    int
	TokensIn     int
	TokensOut    int
	LinesAdded   int
	LinesRemoved int
	ToolCounts   map[toolKind]int
	fileOrder    []string
	files        map[string]*touchedFile
}

const (
	contextWindowTokens = 200_000
	costPerInputToken   = 3.0 / 1_000_000
	costPerOutputToken  = 15.0 / 1_000_000
)

func newSessionStats() *sessionStats {
	return &sessionStats{
		StartedAt:  time.Now(),
		ToolCounts: map[toolKind]int{},
		files:      map[string]*touchedFile{},
	}
}

func (s *sessionStats) cost() float64 {
	return float64(s.TokensIn)*costPerInputToken + float64(s.TokensOut)*costPerOutputToken
}

func (s *sessionStats) contextPct() float64 {
	pct := float64(s.TokensIn+s.TokensOut) / contextWindowTokens
	if pct > 1 {
		return 1
	}
	return pct
}

func (s *sessionStats) touch(path string, wrote bool) {
	f, ok := s.files[path]
	if !ok {
		f = &touchedFile{Path: path}
		s.files[path] = f
		s.fileOrder = append(s.fileOrder, path)
	}
	if wrote {
		f.Wrote = true
	} else {
		f.Read = true
	}
}

// touchedFiles returns files in first-touch order, most useful for the drawer.
func (s *sessionStats) touchedFiles() []*touchedFile {
	out := make([]*touchedFile, 0, len(s.fileOrder))
	for _, p := range s.fileOrder {
		out = append(out, s.files[p])
	}
	return out
}

func formatTokens(n int) string {
	if n < 1000 {
		return fmt.Sprintf("%d", n)
	}
	s := fmt.Sprintf("%.1fk", float64(n)/1000)
	return strings.Replace(s, ".0k", "k", 1)
}
