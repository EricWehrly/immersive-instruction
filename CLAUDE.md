# Immersive Instruction

Real machines you can take apart and ask questions of, in Godot 4.8: a tokamak and an LHC dipole.

Design: `docs/gdd.md`. Order of work: `docs/roadmap.md`. Plans: `docs/plans/`. Choices: `docs/decisions.md`.

## Commands

- Fresh checkout: `bash tools/setup.sh`
- `source .envrc && verify.sh`
- `source .envrc && test.sh`
- Launch Godot only through `godot.sh`; rendering needs `godot.sh --force-windowed`.

## Rules

- No comments in `project.godot`; the editor deletes them.
- Systems talk through the toolkit's `EventBus`. No own signals. UI raises events and never calls an exhibit.
- One unit is one metre, and machines are at true size. Every number in a spec has a source, or is marked
  `estimated`.
- A part id (`tokamak.magnets.toroidal`) names the node, its knowledge entry and what an answer points at.
  Renaming one is a change to all three.
- Everything shipped, models and voices included, has an open licence. Credit it in `CREDITS.md` in the
  same commit.
- Commits cite `[take-apart]` or `[ask-the-machine]`.
