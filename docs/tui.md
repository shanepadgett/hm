# TUI notes

- Use `.gsx` as source; regenerate `*_gsx.go` with `mise run agent:gen`.
- Use go-tui native flex: row `flex gap-1 grow`; panes `grow border-rounded p-1 flex-col gap-1`.
- Leave normal layout containers unclipped; `overflow-hidden` clips through `ContentRect()` and can shift child rendering.
- Prefer `grow` before CSS reflexes like `w-full flex-1 min-w-0`.
