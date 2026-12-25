# Friction

Traps in this repo's own tooling: what happened, the cause, the fix. Cross-project ones go in
`~/.claude/docs/learnings.md`.

## A pressed `CheckButton` hides its own label

The toolkit's `UiBaseTheme` draws a pressed `CheckButton` with its text in the fill colour. Overridden for the
one in `ui/exhibit_panel.gd`. Fix: in the theme, the next time the toolkit gets a branch.

## The toolkit checkout always shows about 160 changed files

Godot 4.8 adds lines to the `.import` files of `addons/guide` and `addons/gut` when it imports them, and
`addons/` links into `lib/edub-toolkit`. Nothing was edited: never commit those, only the pinned commit.
Fix: goes away when the toolkit itself moves to 4.8.
