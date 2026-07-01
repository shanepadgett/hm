# TypeScript / JavaScript TUI Options (Full-Screen)

This document summarizes the main options in the TypeScript/JavaScript ecosystem for building full-screen Terminal User Interfaces (TUIs), based on current research (as of mid-2026).

The goal is to help decide on the rendering stack for `hm` (a potential open-source agentic CLI/TUI, modeled after tools like the xAI Grok CLI).

## Key Concepts for Full-Screen TUIs

- **Alternate Screen Buffer**: Switches the terminal to a separate buffer (like `vim`, `htop`, `less`). The app takes over the screen; original content + scrollback is restored on exit.
- **Raw Mode**: Disables line buffering so the app receives every keystroke.
- **Inline vs Full-Screen**:
  - Inline: Output stays in terminal history (like normal CLI logs).
  - Full-screen: Uses alternate screen for an immersive experience.
- Most serious TUIs combine the above with layout engines (e.g., Yoga for Flexbox) and component models.

## Main Libraries

### 1. Ink (vadimdemedes/ink)
- **Maturity**: Most established and widely used.
- **Paradigm**: Declarative React components (`<Box>`, `<Text>`, etc.) with Yoga Flexbox.
- **Full-Screen Support**:
  - Use `alternateScreen: true` in `render(<App />, { alternateScreen: true })`.
  - This **is** the full-screen mode: switches to alternate buffer, app takes over, content restored on exit.
  - Without it (default), it's inline.
  - Combine with `useStdout()` hook to get `columns`/`rows` and size your root `<Box width={stdout.columns} height={stdout.rows}>` for true takeover.
- **Ecosystem**: Strong (`@inkjs/ui`, `ink-ui`, Pastel for CLI structure).
- **Usage in Production**: Powers many AI agent CLIs (Claude Code, Gemini CLI, etc.).
- **Pros**:
  - Excellent React DX (familiar if you know web React).
  - Mature, well-documented, good TypeScript support.
- **Cons**:
  - Pure JS → some performance complaints (memory usage, FPS caps in high-update scenarios).
  - Recent discussions note it can strain for very complex/full-screen agent UIs.
- **When to Choose**: If you want maximum ecosystem maturity and don't need extreme performance.
- **Repo**: https://github.com/vadimdemedes/ink

**Example Full-Screen Setup**:
```tsx
import { render, useStdout, Box } from 'ink';

const App = () => {
  const { stdout } = useStdout();
  return (
    <Box width={stdout.columns} height={stdout.rows}>
      {/* Your full TUI */}
    </Box>
  );
};

render(<App />, { alternateScreen: true });
```

### 2. OpenTUI (Anomaly Co.)
- **Maturity**: New but rapidly gaining traction (prominent 2025–2026).
- **Paradigm**: Component-based. Supports React, Solid.js, and vanilla/imperative.
- **Core**: Native **Zig** rendering engine (C ABI + Bun FFI for low overhead).
- **Full-Screen Support**: Strong. Designed for immersive agent-style TUIs (powers OpenCode). Uses alternate screen patterns under the hood. Flexible layouts via Yoga.
- **Features**: Flexbox, rich components (Text, Box, Input, Select, ScrollBox, Code, Diff), focus/keyboard handling, animations (useTimeline), tree-sitter syntax highlighting, Three.js support even.
- **Pros**:
  - High performance (native core).
  - Familiar React/Solid DX.
  - Built specifically for modern agent CLIs.
  - Explicitly compared favorably to Ink for speed/memory.
- **Cons**: Newer ecosystem; requires Zig for building in some cases (though prebuilts exist).
- **Production Use**: OpenCode (AI coding agent), terminal.shop.
- **Quick Start**: `bun create tui`
- **Repo**: https://github.com/anomalyco/opentui
- **Site**: https://opentui.com/

This was the "open TUI" from Anomaly mentioned earlier.

### 3. Rezi
- **Maturity**: Emerging / high-performance focused (active in 2025–2026).
- **Paradigm**: TypeScript/JSX-style components (React-like but **does not** use React to avoid overhead).
- **Core**: Fast native C rendering engine (Zireael).
- **Full-Screen Support**: Structured layout, focus/input handling, routing, widgets. Built for serious terminal apps.
- **Pros**: High perf, native backend, good for complex UIs without React cost.
- **Cons**: Less mature than Ink; smaller community.
- **Repo**: https://github.com/RtlZeroMemory/Rezi
- **Site**: https://rezitui.dev/

### 4. Glyph (semos-labs/glyph)
- **Maturity**: Emerging.
- **Paradigm**: React renderer for the terminal.
- **Features**: Flexbox layout, focus system, full component library. Aimed at full-screen interactive apps.
- **Repo**: https://github.com/semos-labs/glyph

### 5. Lightweight / Low-Level Options
- **`@vr_patel/tui`** (and similar): Zero-dependency, pure ANSI escape codes. TypeScript-native components (spinners, progress bars, boxes, tables, inputs, etc.). Great building blocks if you want to roll lighter or combine with something else.
- **blessed** (chjj/blessed) + forks: Older but powerful imperative/curses-like library. Excellent for complex full-screen with windows, lists, mouse support. Still used when you need direct control.
- **terminal-kit**: Feature-rich for terminal control and UIs. Frequently recommended for full-screen needs.

### 6. Styling Helpers
- **charsm**: Port of Charm's Lipgloss (from Go) to JS/Wasm. Beautiful styling, borders, and layouts. Can be layered on top of any of the above.

## Comparison Summary

| Library     | Paradigm          | Backend       | Full-Screen (alt screen) | Performance | React-like? | Maturity | Best For |
|-------------|-------------------|---------------|--------------------------|-------------|-------------|----------|----------|
| **Ink**     | React components  | Pure JS + Yoga | Yes (`alternateScreen`) | Good       | Yes        | High    | Mature DX, ecosystems |
| **OpenTUI** | React/Solid + Core| Native Zig   | Strong (designed for it) | Excellent  | Yes (opt.) | Medium-High | High-perf agent TUIs |
| **Rezi**    | JSX-style         | Native C     | Yes                      | Excellent  | Partial    | Emerging| Perf without React |
| **Glyph**   | React renderer    | Yoga + ANSI  | Yes                      | Good       | Yes        | Emerging| Full-screen React |
| **blessed** | Imperative        | Pure JS      | Yes (manual)             | Good       | No         | High    | Direct control |

**Trends (2025–2026)**:
- Shift toward **hybrid native cores** (Zig/C) for better performance while keeping TypeScript (and often React) developer experience.
- Bun is popular for FFI speed with native backends.
- Many AI/agent CLIs standardized on Ink historically but are exploring OpenTUI/Rezi for perf.
- Visual design tools like TUIStudio support exporting to Ink, OpenTUI, Blessed, etc.

## Considerations for `hm`

- **If React familiarity is priority** → Ink (with `alternateScreen: true`) or OpenTUI (with React bindings).
- **If raw performance matters** (e.g., heavy updates, complex agent UIs like Grok) → OpenTUI or Rezi. These address some of the pain points people report with pure-JS Ink in production agent tools.
- **Full-screen implementation**:
  - Always enable alternate screen for immersive mode.
  - Use `useStdout()` (or equivalent) to dynamically size to terminal dimensions.
  - Handle resize, raw input, and graceful exit (restore screen).
- **Other factors for hm**:
  - Subagent/spawn patterns, skills, MCP integration (from Grok research).
  - Headless/ACP support (`agent stdio` mode).
  - Terminal capability detection (Kitty protocol, OSC sequences, etc.).
  - Bundled personas/skills for agent behavior.
- **Hybrid approach**: Use a core TUI lib + custom pager/renderer layer (Grok uses a custom `grok-pager` on top of ratatui).
- **Portability**: Most work in Node + Bun. Test across terminals (Ghostty, WezTerm, iTerm, Kitty, tmux).

## Recommendations / Next Steps

1. Prototype a small full-screen "hello world" (counter + input + resize) in **both Ink** and **OpenTUI**.
2. Measure perceived perf and DX.
3. Evaluate ecosystem needs (components, hooks for focus/input, etc.).
4. Consider long-term: If hm aims to be high-perf like Grok's Rust stack, lean toward native-backed options.

## Sources
- Official repos and docs for each library.
- GitHub issues/discussions on full-screen and alternate screen.
- Comparisons in awesome-tuis, Reddit (r/bun), dev.to articles, and recent 2025–2026 blog posts/videos.
- Related research on the xAI Grok CLI (ratatui + crossterm in Rust for reference).

---

*Add this to your planning when you start hacking on hm. Let me know if you want code examples, deeper comparisons, or a starter template sketch.*