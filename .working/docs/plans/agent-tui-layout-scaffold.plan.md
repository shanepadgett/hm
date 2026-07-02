# Agent TUI Layout Scaffold

## Goal

Build the smallest go-tui prototype that proves fullscreen layout works.

## Scope

- Static UI only.
- One fullscreen shell.
- Flexbox-style rows and columns.
- Bordered boxes with simple labels/text.
- Quit key only.
- No fake agent behavior, state model, prompt input, scenario runner, filesystem, subprocess, or config.

## Files

- `experiments/agent-tui/go.mod` — mini Go module for the experiment.
- `experiments/agent-tui/main.go` — create and run the go-tui app.
- `experiments/agent-tui/app.gsx` — static fullscreen layout.
- `experiments/agent-tui/app_gsx.go` — generated from `app.gsx` by `mise run agent:gen`.

## Steps

1. Create `experiments/agent-tui` as its own Go module.
2. Add `main.go` with `tui.NewApp(tui.WithRootComponent(App()))` and error handling.
3. Add `app.gsx` with one component:
   - outer full-height bordered container
   - header row
   - middle row with simple boxed panes
   - footer row with quit hint
4. Add only `q`, `Esc`, or `Ctrl+C` quit handling.
5. Run `mise run agent:gen` to generate `app_gsx.go`.
6. Use `mise run agent:run` for visual inspection.

## Edge cases

- Narrow terminal should still render without panic, even if ugly.
- Generated `*_gsx.go` stays generated; do not hand-edit it.
- Keep all code in package `main`; no subpackages yet.

## Done

- `mise run agent:run` opens the static fullscreen layout.
- `mise run agent:check` passes.
- Changing a pane label/layout only requires editing `app.gsx`.
