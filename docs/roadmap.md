# Roadmap

Design: [gdd.md](gdd.md). Choices: [decisions.md](decisions.md).

| Id | What | Status |
|---|---|---|
| [`take-apart`](plans/take-apart.md) | Exhibits you can pull apart: tokamak, LHC dipole, variants, frame rate, headset | in progress |
| [`ask-the-machine`](plans/ask-the-machine.md) | Ask a question, get an answer from the knowledge base, typed and then spoken | planned |

## Next, in order

1. `tokamak-scene` (take-apart): playable, about 1.5 ms a frame on the 3080; waiting for you to try it
2. `knowledge-base` (ask-the-machine): needs nothing from outside
3. `lhc-dipole` (take-apart)
4. `ask-typed` (ask-the-machine): needs a yes to downloading small models
5. `headset` (take-apart), then `ask-spoken` and `answer-spoken`

## First playable: `tokamak-scene`

**The question it answers:** is pulling a tokamak apart, by itself, a good way to see how one works?

- Hall, ITER at true size, glowing plasma
- One slider takes everything apart in order; clicking a part names it and pulls out that part
- Switch between ITER, SPARC and a spherical design
- Tests for the numbers and the geometry; frame time measured on the 3080

**Not in it:** questions and answers, the headset, the LHC, sound, bolts and pipes.

Commits cite `[take-apart]` or `[ask-the-machine]`.
