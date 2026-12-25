---
id: build-walk-run
type: story
parent: take-apart
status: done
---

# Build it, walk in it, watch it run

What you asked for after the first playable, 2026-12-25. Part of [take-apart](take-apart.md); commits cite
`[take-apart]`. Three milestones, in this order, because the hall and the panel are shared files.

**The machine is already life size**: one unit is one metre and ITER's outer tank is 29 m wide and tall. The
camera stands far enough back to fit it in, which is why it does not look it.

## 1. `put-together`: the way the exhibit opens

Two modes, chosen in the panel: **Build it** (the default until [follow-the-power](follow-the-power.md) put the
socket first) and **Take it apart** (what there was before, unchanged).

You start with the plasma alone. The panel says what is wrong with that, the part that solves it hangs
beside the machine, and you put it in by clicking it or the button. Then the panel says what it is.

| Step | Part | The problem that calls for it |
|---|---|---|
| 1 | `plasma` | Where you start: this is what the rest is for |
| 2 | `magnets.toroidal` | No wall can touch it, so what holds it? |
| 3 | `magnets.solenoid` | A straight field leaks. What twists it, and starts the heating? |
| 4 | `magnets.poloidal` | The ring wants to grow outward and drift. What keeps it in place and in shape? |
| 5 | `vessel` | One breath of air kills it. What keeps the air out? |
| 6 | `blanket` | Magnets cannot hold neutrons. What stops them, and collects their heat? |
| 7 | `divertor` | The helium ash builds up. Where does it go? |
| 8 | `cryostat` | The magnets work only a few degrees above absolute zero. What keeps them cold? |

- The order is the story, not how ITER is really assembled; the panel says so once.
- The question is a new `need:` line in each part's knowledge entry, so there is one text to keep right.
- **One owner:** `machine/machine_assembly.gd` holds the order (given by the builder) and how many parts are
  in. It tells the disassembly which parts are in, which one waits, and which are not here yet.
- Parts not reached are hidden and take no clicks. Clicking a part already in only describes it.
- Back one step is possible; changing the design keeps the step. The spherical design has no cryostat and
  ends one step earlier.
- The camera frames what is there plus the part that waits.

## 2. `walk-inside`: on foot, and a person for scale

- **A person on the hall floor**, a flat dark figure that always turns to face you, standing in front of the
  machine wherever the outside camera is used. Hidden on foot. Drawn from the figures on NASA's Pioneer
  plaque (public domain).
- **Walk** in the panel puts you on the hall floor in front of the machine with the toolkit's
  `FirstPersonWalker` (1.7 m tall, eyes at 1.6 m). The machine goes back together first; the cutaway stays, as
  the way in. Leaving brings back the outside camera where it was.
- **Three places**, by button or keys 1, 2, 3: the hall floor, beside the magnets, inside the plasma chamber.
  A short fade between them.
- **Walkways** where there is nothing to stand on: a ring inside the chamber, and one beside the coils. Plain
  grey deck, visibly not part of the machine. ITER's chamber is about 7 m tall; SPARC's and the
  spherical one's are barely a person high, which is worth feeling.
- Parts are solid on foot. Colliders are made from the part meshes the first time you walk, not before.
- Aim and click to have a part described. Esc frees the mouse, a click takes it back.
- The LHC dipole's beam pipes are 56 mm wide, so there you walk beside the magnet, not in it.

## 3. `how-it-works`: parts that work, with pause

- **One clock for everything that moves**, `machine_time`, fed to every shader. Pausing eases it to a stop and
  running picks up exactly there. Panel button and the space bar.
- Each part has a drawing of what it does, shown when that part is chosen or has just been put in, and labelled
  as a drawing:

| Part | What moves |
|---|---|
| `plasma` | The glow flows round the ring; particles spiral along the field lines |
| `magnets.toroidal` | Current runs round each D |
| `magnets.solenoid` | Current runs round the column, and the plasma's own current answers |
| `magnets.poloidal` | Current runs round the rings |
| `blanket` | Neutrons fly straight out of the plasma and stop in the blocks |
| `divertor` | The outermost plasma streams down to the plates |

- Positions are computed in the shaders, so the processor does nothing per particle.
- The vessel and the cryostat hold still. That is their job.

## Done when

- All of it works on the three designs, by mouse and by test: tested; the mouse on foot is not tried by hand yet.
- Frame time measured again, on foot inside ITER too; the target stays 11.1 ms: [2.25 ms](take-apart.md#frame-time).
- Pictures of each step, looked at: most of them, not every step of every design.

## Open questions

Nothing blocks; each has a default in use.

1. **Order of the build.** Default: the story above. Alternative: strictly inside out (plasma, divertor,
   blanket, vessel, magnets), nearer to real assembly but the magnets then come as an afterthought.
2. **Should building ever refuse a wrong part?** Default: no, one part waits at a time. Alternative: all parts
   lie around and you pick; more of a puzzle, and it needs a wrong-answer path for each pair.
