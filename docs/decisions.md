# Decisions

Newest last. "By default" means Claude chose it and you can overturn it.

| Date | Decision | By | Why |
|---|---|---|---|
| 2026-12-24 | Everything shipped has an open licence; not commercial | you | No distribution problems |
| 2026-12-24 | Typed question and written answer come before voice | you | First requirement of the conversation half |
| 2026-12-24 | When the knowledge base has no answer, say so and log it | you | Gaps get patched from outside for now |
| 2026-12-24 | Godot 4.8, Forward+ | default | Newest installed; your other games move there later in one sweep |
| 2026-12-24 | Toolkit pinned to its `main` | default | Nothing to push first; a branch gets made at the first toolkit change |
| 2026-12-24 | The LHC exhibit is one main dipole | default | Most of the machine is 1,232 of these |
| 2026-12-24 | The gap decision is made by code, not by the model | default | Small models invent rather than decline |
| 2026-12-24 | Work lands on `main`; there is no GitHub remote yet | default | Creating one is your call. Until then the only copy is on F: |
| 2026-12-24 | The exhibit opens with a third of the machine cut away | default | Closed, it is a steel drum and nothing shows |
| 2026-12-24 | Whatever a picked part has to pass through fades to a ghost and lets clicks through | default | Otherwise the part sticks half out of a solid wall |
| 2026-12-24 | ITER is drawn with 432 wall blocks, not 440 | default | Equal blocks in nine equal sectors; the real eight extras fit round ports, which come with `machine-detail` |
| 2026-12-24 | Each design is framed to fill the view | default | SPARC at ITER's distance would be a speck. The cost: they look the same size until there is a size cue |
| 2026-12-25 | It opens in a mode where you put the machine together, starting from the plasma | you | You learn each piece as you need it |
| 2026-12-25 | You can walk around inside at life size; a flat figure of a person gives the scale otherwise | you | The machine was life size already, but nothing showed it |
| 2026-12-25 | Working parts are animated, and pause and resume | you | |
| 2026-12-25 | The voice is Kokoro. One model downloaded, not four | you | Best to your ear. Quality first, then speed, then size, but no big cost for a small gain |
| 2026-12-25 | The build order follows the story (plasma, magnets, vessel, blanket, divertor, cryostat), not real assembly | default | Each part answers the problem the last one leaves |
| 2026-12-25 | The scale figure is the pair from NASA's Pioneer plaque, filled in | default | Public domain, known everywhere, and the plaque itself says the woman is 1.68 m |
| 2026-12-25 | A working is shown for one part at a time, the chosen one | default | All at once is a tangle |
| 2026-12-25 | Trace the power back from a wall socket with a joule monitor; other sources on the same monitor, fission included | you | |
| 2026-12-25 | One design turns into another part by part, as far as a fission reactor | you | |
| 2026-12-25 | The power plant around the reactor is built, but does not come apart, and the reactor can still be seen alone | you | |
| 2026-12-25 | Sound cues are named and wired now, silent until there are sounds | you | |
| 2026-12-25 | It opens at the socket; Build it starts where the trace ends | default | The trace gives the plasma its reason |
| 2026-12-25 | Anything past the machine's wall is labelled as what a power plant would add | default | No tokamak has ever made electricity |
| 2026-12-25 | ITER and the spherical design are drawn at matched size while one turns into the other | default | They differ five times in size, so swapped parts would be specks |
| 2026-12-25 | The voice runs on the graphics card | default | First words in 0.2 s against 3 s on the CPU, for 1 GB of its memory. To be measured again with a headset |
| 2026-12-25 | Turning one design into another is a fourth mode, Change; nothing runs and nobody walks while parts are changing | default | Two machines stand in one place then, and neither is whole |
| 2026-12-25 | The fission reactor cannot be walked in yet | default | The decks and the way in are made for a ring; a core about 3 m across under water needs its own |
| 2026-12-25 | An answer rests on one entry, and is shown only if its numbers and names are in that entry | default | A gap is better than an invented answer |
| 2026-12-25 | The entries are found by word search, without an embedding model | default | On questions it had not met it found a right entry for 50 of 54 |
| 2026-12-25 | The language model runs as a separate program the game talks to (llama-server), not inside a Godot plugin | default | 28 MB against 367 MB, a plain MIT licence, and no GPL part. Ollama stands in until a small model is chosen |
| 2026-12-26 | A small sentence matcher finds the entry, and the entry is shown as written; no writing model. Replaces the choices above to rest an answer on one entry and to find it by word search | you | It cannot invent, takes 46 MB and leaves the graphics card alone |
| 2026-12-26 | Between sure and not knowing, the box shows the closest entry and two more to pick from | default | 12 of the 13 unseen questions it was unsure of had the right one among the three |
| 2026-12-26 | An answer takes the place of the part's text in the panel | default | Both at once run off the bottom of the screen |
