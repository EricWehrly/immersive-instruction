---
id: follow-the-power
type: story
parent: take-apart
status: done
---

# Follow the power

What you asked for on 2026-12-25, after [build-walk-run](build-walk-run.md): start at a wall outlet and trace the
power back to the gas, compare other sources on the same monitor, see the power plant around the machine, and
change one design into another part by part, as far as a fission reactor. Part of [take-apart](take-apart.md);
commits cite `[take-apart]`.

**No tokamak has ever fed a socket.** ITER will not make electricity at all. So everything past the machine's
wall is labelled "a power plant would add this", and the monitor says "if" where it means it.

## 1. `outlet`: start at the socket

A mode of its own beside Build and Take apart: **Trace power**, and the exhibit opens on it. A socket on
a post in the hall, a monitor plugged into it, joules counting up. One button goes one step back:

| Step | Id | The question that leads on |
|---|---|---|
| 1 | `power.outlet` | The monitor is counting joules. Who is pushing them down the wire? |
| 2 | `power.generator` | A magnet turning inside coils. What turns it? |
| 3 | `power.turbine` | Steam blowing through blades. What boils the water? |
| 4 | `power.steam` | Hot water from the machine, through thin tubes. What heated that? |
| 5 | `power.coolant` | Pipes that run through the wall blocks. Why are the blocks hot? |
| 6 | `tokamak.blanket` | Neutrons stop in them. Where do the neutrons come from? |
| 7 | `tokamak.plasma` | Two kinds of hydrogen fusing. **Build it** starts here |

- The camera eases from one station to the next. At each, that station's part runs and the rest goes quiet.
- What carries the power is drawn in one colour family all the way: current in the wire, turning shaft, steam,
  hot water, neutrons. Water going back is blue. It all pauses and resumes with everything else.
- Said once, at the outlet: a real plant has transformers and the grid between, and they are left out here.

## 2. `power-plant`: what stands around the machine

At true size, behind the reactor, with its walls cut so you can see in: reactor room wall, coolant pipes,
steam generators, turbine and generator. You see it and walk through it; it does not come apart.

- **The reactor alone stays exactly as it is now.** One switch shows or hides the plant. It is on in Trace the
  power and on foot, off in Build, Take apart and Change.
- One plant for every design, sized for what ITER's heat could drive.

| Thing | Size | Source |
|---|---|---|
| Turbine, 150 MW | 20 x 8.5 x 6 m | [Siemens SST-800](https://enginesphysics.blogspot.com/2025/09/siemens-sst-800.html), second-hand |
| For comparison, 700 MW with its generator | 53 x 17 m | [GE STF-N700](https://www.ge.com/steam-power/products/steam-turbines/stf-n700) |
| Steam generators, generator, pipes, rooms | | `estimated` |

## 3. `energy-scales`: the same monitor, other sources

The monitor shows what the source behind the socket puts out: joules each second, and a running count.
Two kinds, never on one axis:

| Makes, for as long as it runs | Joules each second | Source |
|---|---|---|
| An ordinary US socket, the most it can pass | 1,800 | 15 A at 120 V, voltage `estimated` |
| Large diesel generator | 3 million | [Cat C175-16](https://www.cat.com/en_US/products/new/power-systems/electric-power/diesel-generator-sets/18500478.html) |
| SPARC, if it drove a steam plant | about 46 million | 140 MW of heat at 33% |
| ITER, if it drove a steam plant | about 165 million | [500 MW of heat](https://www.iter.org/faq) at 33% |
| ARC, planned | about 400 million | [MIT News](https://news.mit.edu/2024/commonwealth-fusion-systems-unveils-worlds-first-fusion-power-plant-1217) |
| Fission reactor | 1 billion | [US DOE](https://www.energy.gov/ne/articles/infographic-how-much-power-does-nuclear-reactor-produce) |
| Hoover Dam, everything open | 2.08 billion | [US Bureau of Reclamation](https://www.usbr.gov/lc/hooverdam/faqs/powerfaq.html) |

| Holds, and then it is empty | Joules | Source |
|---|---|---|
| AA battery | 14 thousand | [Wikipedia](https://en.wikipedia.org/wiki/AA_battery), its table is unsourced |
| One uranium pellet, as heat | about 21 billion | [University of Michigan](https://css.umich.edu/sites/default/files/2026-08/CSS11-15_0.pdf): about 1 ton of coal |
| One gram of fusion fuel, as heat | about 324 billion | [Wikipedia](https://en.wikipedia.org/wiki/ITER): 90,000 kWh |

- A source that holds counts up to its total and stops, and the monitor says how long the others need to
  match it. A gram of fusion fuel is about eleven minutes of ITER's heat.
- **The unflattering half is on the monitor too.** Beside ITER's 165: the site itself draws
  [110 million, with peaks of 620](https://www.iter.org/node/2751). JET's record was heat, and less than went in.
- The spherical design runs on plain deuterium, which makes next to nothing. Its outlet is dead, and says why.

## 4. `walk-the-diff`: change one design into another

Pick where you are and where you are going, then step. Each step swaps one part and says what changed and why.
Back works too. A part with no counterpart leaves or arrives by itself.

- **Between tokamaks**, parts match by id. ITER is about five times the size of the spherical design, so they
  are drawn at matched size while you step, with the person scaled to suit and a label saying so, then ease to
  true size at the end.
- **To fission**, the whole heat source goes and most of the plant stays standing. The fission reactor is a
  fourth design built from the same kind of parts, so it also builds up, comes apart and answers questions.
  True size throughout: the two are comparable.
- **Built as a fourth mode, Change.** At the end one button takes the new machine apart; it is the same machine
  as picking it directly. Nothing runs and nobody walks while the parts are changing.
- **The fission reactor cannot be walked in yet.** The decks and the way in are made for a torus.

| Tokamak | Fission | Why |
|---|---|---|
| Plasma | Fuel rods | Joining light atoms, splitting heavy ones |
| Magnets | nothing | Solid fuel needs no holding |
| nothing | Control rods | Fusion stops when you stop pushing; fission has to be held back |
| Blanket | The water round the fuel | Both catch neutrons and carry the heat off |
| Vacuum vessel | Pressure vessel | One keeps air out, the other keeps [155 bar](https://en.wikipedia.org/wiki/Pressurized_water_reactor) in |
| Divertor | nothing | Fission ash stays in the rods, and keeps giving off [heat after shutdown](https://en.wikipedia.org/wiki/Decay_heat) |
| Cryostat | Containment | One keeps cold in, the other keeps the worst in |

Sizes come from the AP1000: vessel 4.04 m inside and about 12 m tall, 157 fuel assemblies 4.27 m long. Those
are from search summaries of [IAEA](https://aris.iaea.org/) and US regulator documents; open the page behind
each before it goes in a spec, or mark it `estimated`.

## 5. `sound-cues`: named now, silent until there are sounds

Every moment that should make a sound plays a named cue through the toolkit's `Sfx`. The cue map lists each
with no sound files, so adding a sound later is a line in `resources/sfx/sfx_cues.json` and no code.

| Moments | Running, and they pause with the machine |
|---|---|
| A part seats or comes out; the plug goes in; a switch; a footstep on floor or deck; the monitor changes source or fills up; a shot starts or ends | Plasma, magnets, coolant, steam, turbine, generator |

A test fails if the code plays a cue the map does not list, the running ones included.

## Order

New files first (energy figures, monitor, plant, fission design, knowledge entries, cue map), beside the work
on walking and animation. The mode choice, panel and hall edits wait until both of those are on `main`, since all
three change the same files.

## Done when

| Goal | Checked by |
|---|---|
| From a cold start you reach the plasma from the outlet with one button, and pause anywhere on the way | `test_power_tour.gd` |
| With the plant hidden, the reactor's pictures match the ones from before this story | ITER side by side, 2026-12-25: the same but for the two figures and the moving plasma |
| Every number on the monitor has a source, or says it is estimated | `test_power.gd` |
| ITER to spherical and ITER to fission both walk forward and back, ending on the same machine you get by picking it directly | `test_machine_change.gd` |
| Every cue in the code is in the map, and the running ones stop on pause | `test_sfx_cues.gd`, `test_power_tour.gd` |
| 90 fps at 1080p on the 3080 with the plant showing | [1.8 to 2.0 ms average](take-apart.md#frame-time), 11.1 allowed |
| No pipe cuts through a machine, a pump or a wall except where it has a collar or a sleeve | `test_power.gd`, all four designs |

**Seen in the pictures and left as they are:** the turbine and generator casings are dark on the camera's side;
a white glare in the floor at the turbine stop, cause unknown; the control rods read as a dense gold thicket.

## Open questions

Nothing blocks; each has a default in use.

| Question | Default | The other way costs |
|---|---|---|
| Does it open at the outlet, or on Build it? | The outlet, with Build it where the trace ends | One line to change; you lose the reason the plasma matters |
| ITER to spherical: matched size or true size? | Matched while you step, true at the end | True size shows how small the spherical one is, but the swapped parts are specks inside ITER |
| A plant per design, or one for all? | One, sized for ITER | Three more plants to build; a fission turbine is over twice as long |
| Which fission reactor? | Pressurised water, the common kind | A boiling-water one drops the steam generators, a step the trace leans on |
