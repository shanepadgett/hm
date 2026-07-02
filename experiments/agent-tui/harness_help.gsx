package main

// Help overlay content: every key and slash command in one place. The
// <modal> wrapper lives in harnessApp.Render because modals can only be
// mounted from a struct component.

templ HarnessHelpBody(s paletteScheme) {
	<div class="flex-col border-single p-2" width={54} borderStyle={borderOnStyle(s.Color("border.focus").Hex, s.Color("bg.panel").Hex)} background={panelStyle(s)}>
		<span textStyle={tokenStyle(s, "accent").Bold()}>hm · help</span>
		<br />
		<span textStyle={tokenStyle(s, "fg.muted")}>keys</span>
		@HarnessHelpRow(s, "enter", "send prompt")
		@HarnessHelpRow(s, "ctrl+j", "newline in composer")
		@HarnessHelpRow(s, "esc", "blur composer, then interrupt turn")
		@HarnessHelpRow(s, "ctrl+e", "expand / collapse last tool run")
		@HarnessHelpRow(s, "click", "expand / collapse any tool run")
		@HarnessHelpRow(s, "ctrl+o", "toggle session panel")
		@HarnessHelpRow(s, "pgup/pgdn", "scroll timeline (wheel works too)")
		@HarnessHelpRow(s, "ctrl+g", "this help")
		@HarnessHelpRow(s, "ctrl+c", "quit")
		<br />
		<span textStyle={tokenStyle(s, "fg.muted")}>commands</span>
		@HarnessHelpRow(s, "/help", "open this help")
		@HarnessHelpRow(s, "/clear", "clear conversation and stats")
		@HarnessHelpRow(s, "/panel", "toggle session panel")
		@HarnessHelpRow(s, "/theme", "cycle themes")
		@HarnessHelpRow(s, "/quit", "exit")
		<br />
		<span textStyle={tokenStyle(s, "fg.muted")}>esc to close</span>
	</div>
}

templ HarnessHelpRow(s paletteScheme, binding string, desc string) {
	<div class="flex gap-1">
		<span textStyle={tokenStyle(s, "accent")} width={12}>{binding}</span>
		<span textStyle={tokenStyle(s, "fg.default")}>{desc}</span>
	</div>
}
