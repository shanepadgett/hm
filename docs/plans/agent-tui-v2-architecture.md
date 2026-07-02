# ADR: agent-tui v2 architecture

Status: accepted. Governs all planning and implementation in `experiments/agent-tui-v2/`.

## Context

`experiments/agent-tui` (v1) proved the look and feel of the agent harness but its
construction rotted:

- `harnessApp` is a god struct: composer input, drawer animation, scroll/sticky,
  spinner, theme, notices, session accounting, and sim-event application all hang
  off one receiver.
- Plain struct fields (`turns`, `stats`, `notice`, `sticky`) plus a manual `rev`
  counter and `bump()` calls scattered through every handler fight go-tui's
  reactive `State[T]` model.
- Domain accounting (tokens, cost, touched files) lives inside UI event handlers
  (`onSimEvent`, `recordTool`), so it cannot be tested without the UI.
- Hand-rolled scrollbar and drawer easing duplicate framework facilities.

v2 is a fresh folder, not a port. UI behavior will change. This ADR fixes the
architecture so future plans can define whatever components and simulation the
demo needs without re-litigating structure.

## Decision

Three packages, one module, in `experiments/agent-tui-v2/`:

```
experiments/agent-tui-v2/
  go.mod                  module: own module, mirrors v1 tooling
  main.go                 wire engine + session + ui, tui.NewApp, app.Run()
  engine/                 simulated agent loop — pure Go, NO tui import
  session/                domain model — pure Go, NO tui import
  ui/                     all .gsx components and UI-only helpers (theme, format)
```

### engine/ — the simulated agent

Owns everything about producing agent behavior. Knows nothing about display.

- Emits typed events on a channel. Event kinds are open for future plans
  (tool start/end, reply deltas, turn lifecycle, errors, whatever the demo
  needs); each new behavior is a new event kind, never a UI call.
- Public shape (names indicative, plans may refine):

```go
type Engine struct { ... }
func New() *Engine
func (e *Engine) Events() <-chan Event   // buffered
func (e *Engine) Submit(prompt string)   // starts a turn goroutine
func (e *Engine) Interrupt()             // cancels the active turn
```

- Turn goroutines use the double-select shutdown pattern from the go-tui
  streaming guide (check cancel/stop before work and before send). `main.go`
  passes `app.StopCh()` into the engine so goroutines die with the app.
- Every event carries a turn sequence number so late events from an
  interrupted turn are discarded (v1's `Seq` idea, kept).
- Fake content generators (files, diffs, replies) live here.

### session/ — the domain model

The Elm-flavored part: one model, one mutation seam.

- Holds conversation truth: turns, tool calls, replies, stats, cost, touched
  files — whatever future plans add. Plain Go structs.
- Exactly one write path for engine data:

```go
func (s *Session) Apply(ev engine.Event)
```

  All accounting (token counts, cost, diff line counts, file touches) happens
  inside `Apply` or session methods it calls. Never in UI handlers.
- User-initiated domain mutations (e.g. clear conversation) are named methods
  on `Session`, called from UI handlers on the main loop.
- Reads are plain methods/fields. UI renders directly from them.
- Concurrency rule: `Session` is only ever touched from the go-tui main event
  loop (watcher callbacks and key handlers are serialized there), so it needs
  no locks. Engine goroutines never hold a `*Session`.
- Fully testable with `go test` — feed events, assert model.

### ui/ — components

Idiomatic go-tui component tree. Use the framework; do not rebuild it.

**Root component (orchestrator)**
- Owns shared state: `*session.Session`, the engine handle, theme, and any
  cross-component `*tui.State` values (help open, drawer open, ...).
- Owns the single engine watcher:

```go
func (r *root) Watchers() []tui.Watcher {
    return []tui.Watcher{
        tui.Watch(r.engine.Events(), func(ev engine.Event) {
            r.session.Apply(ev)
            r.rev.Update(func(v int) int { return v + 1 })
        }),
    }
}
```

- `rev *tui.State[int]` is the ONLY manual invalidation in the app, bumped in
  exactly this one place (session is plain Go, so something must mark the UI
  dirty after `Apply`). Children needing "session changed" signals take `rev`
  or use `tui.OnChange(rev, ...)`. No other `bump()` anywhere.
- Owns global keybindings only: quit, help, drawer toggle, interrupt.

**Child components**
- One struct component per `.gsx` file. Each owns its widget-local state as
  `*tui.State` fields (scroll offset, sticky flag, input text, expansion,
  animation progress), its own `KeyMap()`, `HandleMouse`, and `Watchers()`.
  The mount system caches instances, so local state survives parent re-renders
  — rely on that instead of lifting state to the root.
- Small pure `templ` components (badges, rows, cards) live in the file of the
  struct component that uses them; promote to a shared file only when a second
  owner appears.
- Communication, in preference order:
  1. Constructor props: `*session.Session`, shared `*tui.State`, plain values.
  2. Callback fields for child→parent intents, e.g. composer takes
     `onSubmit func(string)`; root passes a func that calls
     `engine.Submit` / slash-command handling. Children never import engine.
  3. `tui.Events[T]` topic bus only for genuine fire-and-forget between
     components that must not know each other. Default is no bus.
- Key scoping via conditional `KeyMap()` (return different/nil bindings based
  on state) and `OnStop` for modes, per the multi-component guide. Remember:
  two components may not both register `Stop` handlers for the same key.

### Data flow (one direction)

```
keyboard ──> component KeyMap ──> callback ──> engine.Submit / session method
engine goroutine ──> event chan ──> tui.Watch (main loop) ──> session.Apply ──> rev bump ──> render
render: components read session + local state with .Get()
```

## Rules for future plans

1. `engine/` and `session/` never import go-tui. `ui/` never spawns engine
   goroutines directly; it calls engine methods.
2. New simulation behavior = new `engine.Event` kind + `session.Apply` case.
   New UI behavior = new component or new local state on an existing one.
   If a plan needs a UI handler to compute domain numbers, the plan is wrong.
3. Use the standard `app.Run()` loop. Engine events flow through `tui.Watch`;
   `Step()`/`Events()` select loops are not needed and not used.
4. Use built-in scrolling: `scrollable`/`overflow-y-scroll`, framework
   scrollbar, and the sticky-bottom pattern from the streaming guide
   (`scrollY.Set(math.MaxInt)` while sticky; `sticky.Set(newY >= maxY)` on
   manual scroll). No hand-rolled scrollbars.
5. Animation: `tui.OnTimer` in the owning component's `Watchers()`, driving a
   local `*tui.State`. Keep it simple — no easing helpers unless a plan
   explicitly wants the polish.
6. Theme is a UI concern. It lives in `ui/`, owned by root, passed to children
   as a prop or shared state. Engine and session never see it.
7. State discipline: anything read by `Render()` that changes over time is a
   `*tui.State` or reached via the `rev`-guarded session. No shadow plain
   fields with manual bumps.
8. Tests: engine and session get plain Go tests. UI correctness is verified
   visually via the run task; no UI test scaffolding unless a plan asks.
9. Tooling mirrors v1: `tui generate ./...`, goimports, vet, staticcheck.
   The first implementation plan adds `mise.toml` tasks (`agent2:*` or
   similar) and decides whether v1 stays.

## Example skeleton (shape, not spec)

`engine/engine.go`:

```go
type EventKind int
type Event struct {
    Seq  int
    Kind EventKind
    // payload fields per kind
}
```

`session/session.go`:

```go
type Session struct {
    Turns []Turn
    Stats Stats
}
func (s *Session) Apply(ev engine.Event) { /* switch ev.Kind — all accounting here */ }
func (s *Session) Clear()                { /* user intent */ }
```

`ui/composer.gsx` (child with local state + callback):

```go
type composer struct {
    input    *tui.State[string]
    onSubmit func(string)   // root decides: engine.Submit or slash command
}
func Composer(onSubmit func(string)) *composer { ... }
```

`ui/root.gsx`:

```go
type root struct {
    session *session.Session
    engine  *engine.Engine
    rev     *tui.State[int]
    // shared UI state: theme, drawerOpen, helpOpen, ...
}
// Render mounts @Timeline(r.session, r.rev, ...), @Composer(r.submit), @Drawer(...), @Statusbar(...)
```

## Consequences

- Engine and session evolve and test independently of any UI decision.
- UI redesigns are component-file changes; the root wiring rarely moves.
- The one `rev` bump is a known wart, accepted because session stays plain Go
  and testable; it is confined to a single line in the root watcher.
- Plans that add features name: the event kinds (engine), the Apply cases
  (session), and the component files + props (ui). That is the whole checklist.
