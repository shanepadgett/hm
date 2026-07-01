# Grok CLI Investigation Notes

> Reverse engineering notes on the official xAI Grok CLI (`grok`).  
> Goal: Understand how a production-grade agentic TUI CLI is built so we can design/implement `hm`.

**Date of investigation:** 2026-06-19  
**Binary version observed:** `grok 0.2.56 (4d4448c98df) [stable]`

## Binary Nature

- The real executable is **a native compiled binary**, not JavaScript, Python, or a shell script.
- Location chain:
  - `~/.local/bin/grok` → `~/.grok/bin/grok` → `~/.grok/downloads/grok-macos-aarch64`
- File type: `Mach-O 64-bit executable arm64` (~112 MiB)
- **Language: Rust** (very high confidence)
  - Embedded rustc paths: `/rustc/<commit-hash>/library/alloc/src/...` and `core/src/...` (two different compiler commits observed)
  - `__rust_rust_begin_unwind`, `__rust_begin_short_backtrace`, `__rust_end_short_backtrace`
  - Classic Rust runtime strings (`RUST_MIN_STACK`, "fatal runtime error: something here is badly broken!", "internal error: entered unreachable code")
  - Monomorphized generics (extremely long `minijinja::...{{closure}}` paths with `alloc::`/`core::iter`)
  - Cargo registry paths: `/Users/admin/.cargo/registry/src/git.twitter.biz-.../crossterm-0.28.1/...`, `ratatui-0.29.0/...`, etc.
  - Jemalloc usage, `rustc-demangle`, many Rust crates (tokio, sentry, minijinja, chromiumoxide, smithy-rs, vte, etc.)
- No Go, Python C-API, or Node native runtime markers found.

The binary is closed-source (distributed via `curl -fsSL https://x.ai/cli/install.sh | bash`).

## Filesystem Layout (`~/.grok/`)

```
~/.grok/
├── bin/grok -> ../downloads/grok-macos-aarch64
├── downloads/grok-macos-aarch64
├── bundled/
│   ├── manifest.json
│   ├── agents/          # explore.md, general-purpose.md, plan.md
│   ├── personas/        # *.toml (implementer, reviewer, etc.)
│   ├── roles/           # *.toml
│   └── skills/          # design/, execute-plan/, implement/, review/, etc. + shared/
├── skills/              # User-installed skills (SKILL.md + scripts)
├── config.toml
├── auth.json
├── sessions/
├── projects/
├── worktrees.db
├── models_cache.json
├── CHANGELOG.{md,json}
├── README.md            # ~98kB — excellent architecture docs
├── hooks/
├── logs/
└── vendor/
```

Key insight: **A huge amount of "intelligence" and behavior lives in data files** (markdown + toml prompts, SKILL.md definitions) rather than being hardcoded in Rust.

## cmux Integration

When using inside `cmux.app`:

1. cmux zsh integration installs a shell function wrapper:
   ```zsh
   grok() { "${_CMUX_GROK_WRAPPER}" "$@"; }
   ```

2. The bundled shim (`/Applications/cmux.app/.../bin/grok`) is a bash script that:
   - Finds the "real" grok in PATH (skipping itself)
   - Detects `CMUX_SURFACE_ID`
   - If inside cmux and hooks not disabled: calls `cmux ... hooks grok install`
   - Sets `CMUX_AGENT_LAUNCH_*` environment variables (kind, executable, argv base64, cwd)
   - `exec`s the real grok

This explains the `which grok` output order.

## TUI Implementation

Full-screen flicker-free TUI with excellent scrollback restoration.

**Core crates (confirmed from binary strings):**

- `ratatui` 0.29.0 + `ratatui-core` 0.1.0
- `crossterm` 0.28.1
- `tui-scrollbar` 0.2.2
- `vte` (0.14/0.15) — escape sequence parser

**How the experience is achieved:**

- **Double-buffered rendering** via ratatui's `Buffer` + diffing → only changed cells sent.
- **Alternate screen buffer** (crossterm `EnterAlternateScreen` / `LeaveAlternateScreen`).
  - Previous terminal content and scrollback are preserved on exit.
  - Flag: `--no-alt-screen` (also supports "always" / "auto").
- **Viewport modes**: `Viewport::Fixed`, inline viewport probing, "inline" mode.
- **Input & protocols**:
  - Kitty keyboard protocol (disambiguation, reporting)
  - OSC 8 (hyperlinks)
  - OSC 52 (clipboard)
  - Terminal capability detection + graceful fallbacks (Ghostty, WezTerm, iTerm2, Kitty, tmux, legacy VTE)
- Custom higher layer: `xai-grok-pager` (internal crate) handles:
  - Markdown rendering
  - Images / prompt images
  - Mermaid diagrams (worker thread + cache)
  - Link opening
  - Scrollback / pager behavior
  - Slash commands, etc.

Ratatui's architecture is very close to Charm's Bubble Tea (Elm-style: model, update on messages, view).

## Agent / Runtime Architecture

- **Modes**: Interactive TUI, headless (`-p` / `--single`), Agent mode (`grok agent stdio` using Agent Client Protocol / ACP).
- **Skills system** (core extensibility mechanism):
  - `SKILL.md` files with `name`, `description`, `when-to-use`, `argument-hint`
  - Strict "Tool-Call Discipline" rules (tool call must precede narration)
  - Can include Python helper scripts
  - Bundled skills (implement, review, design, execute-plan, pr-babysit, etc.) + user skills
- **Personas / Roles / Agents** (bundled TOML + MD):
  - Implementer, reviewer, security-auditor, test-writer, design-doc-writer, etc.
  - Subagents: `spawn_subagent` tool for parallel specialized workers (effort-based scaling, 1-5 reviewers)
- **Subagent loop** visible in `implement` skill: implement → review → fix until clean.
- **MCP servers**: First-class support (stdio transport observed, e.g. "pencil").
- **Other features**:
  - Git worktrees (`--worktree`)
  - Session persistence + compaction modes (summary/transcript/segments)
  - Memory (cross-session)
  - Sandbox profiles
  - Hooks
  - Introspection: `grok inspect`
  - `grok models`, `grok update`, etc.

Config sources include user `~/.grok/config.toml` and project-level.

## Useful Commands & Introspection

```bash
grok --version
grok --help
grok inspect                 # Shows active skills, agents, MCPs, hooks, config
grok models
grok sessions
grok agent stdio             # Headless ACP mode
grok --no-alt-screen ...
```

Inside the app there is also a rich slash command system.

## Implications for `hm`

1. **TUI stack recommendation**: Start with `ratatui` + `crossterm`. This is the production-grade choice in Rust for exactly this class of tool (confirmed by xAI's own CLI).

2. **Separate concerns**:
   - Core runtime (Rust binary)
   - Behavior via declarative skills/personas (markdown + structured files)
   - Custom pager/view layer on top of ratatui for rich output (markdown, diagrams, images)

3. **Subagents + orchestration** is extremely powerful and appears to be a first-class pattern (spawn specialized workers with different personas, multi-reviewer loops, todo gates).

4. **Skills as the plugin/extension model**: SKILL.md + optional scripts + clear `when-to-use` is a clean way to let users and the system extend capabilities without rebuilding the binary.

5. **Terminal hygiene is non-trivial**: Alternate screen, Kitty protocol, OSC sequences, viewport probing, and graceful degradation for many terminal emulators + tmux take real work.

6. **Bundle high-quality default personas/skills** the way Grok does (implementer/reviewer loops, design docs, etc.). This makes the tool immediately useful.

7. **ACP / stdio agent mode** enables IDE/editor integration.

## Sources of Evidence

- `file`, `ls`, `strings | grep` on the binary
- `~/.grok/README.md` (official docs)
- `grok --help` and `grok inspect` output
- `~/.grok/bundled/` and user `skills/`
- Cargo registry paths and crate versions leaked in the binary
- cmux integration scripts

## Next Steps / Questions for hm Design

- Should hm aim for similar "skills as data" model?
- How much of the ratatui + custom pager approach to replicate early?
- ACP compatibility?
- Worktree + session model?
- Cost / token visibility (see existing plans)?

---

*This document was generated from live investigation of the installed Grok CLI on macOS arm64.*