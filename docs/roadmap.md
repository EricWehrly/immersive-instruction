# Roadmap

Design: [gdd.md](gdd.md). Choices: [decisions.md](decisions.md).

| Id | What | Status |
|---|---|---|
| [`take-apart`](plans/take-apart.md) | Exhibits you can pull apart: tokamak, LHC dipole, variants, frame rate, headset | in progress |
| [`ask-the-machine`](plans/ask-the-machine.md) | Ask a question, get an answer from the knowledge base, typed and then spoken | in progress |

## Next, in order

1. `tokamak-scene` (take-apart): done, and liked
2. [`build-walk-run`](plans/build-walk-run.md) (take-apart): done. Put it together from the plasma out, walk in it
   at life size, watch it run
3. [`follow-the-power`](plans/follow-the-power.md) (take-apart): done. From a wall socket back to the plasma, the
   power plant around the machine, other energy sources on the same monitor, one design turned into another
4. [`knowledge-base` and `ask-typed`](plans/ask-the-machine.md) (ask-the-machine): side by side, in progress. The
   questions a model gets wrong show which entries are missing, and new entries show what a model can do
   - [Starting it up](plans/start-up.md) (take-apart): the visitor flips the switches, from pumping down to steam
5. `lhc-dipole` (take-apart)
6. `headset` (take-apart). `ask-spoken` is done at the desk; `answer-spoken` (Kokoro) has a few recordings

## First playable: `tokamak-scene`

**The question it answers:** is pulling a tokamak apart, by itself, a good way to see how one works?

- Hall, ITER at true size, glowing plasma
- One slider takes everything apart in order; clicking a part names it and pulls out that part
- Switch between ITER, SPARC and a spherical design
- Tests for the numbers and the geometry; frame time measured on the 3080

**Not in it:** questions and answers, the headset, the LHC, sound, bolts and pipes.

Commits cite `[take-apart]` or `[ask-the-machine]`.
