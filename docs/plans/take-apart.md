---
id: take-apart
type: feature
parent: docs/roadmap.md
status: in-progress
---

# Machines that come apart

First half of the project: the exhibits, taking them apart, design variants, frame rate, the headset.

## Structure

`addons/immersive_instruction/`:

| Piece | Owns |
|---|---|
| `geometry/solid_sweep.gd` | Meshes from a cross-section: revolved about Y (whole or a sector), or swept along a planar path. Pure functions |
| `machine/machine_part.gd` | One part: its id, how it moves out, its clickable shape. Knows its children, not its parent |
| `machine/machine_disassembly.gd` | How far apart everything is; moves parts with the toolkit's easing |
| `machine/machine_events.gd` | The bus events: part chosen, pull out, put back, variant asked for, layer switched |
| `exhibits/tokamak/tokamak_spec.gd` | The numbers for one design, with sources |
| `exhibits/tokamak/tokamak_builder.gd` | Spec to part tree. Pure |
| `exhibits/lhc_dipole/…` | The same two files for the dipole |
| `hall/exhibit_hall.gd` | The room, the light, which exhibit is showing |
| `ui/exhibit_panel.gd` | Part name and text, the take-apart slider, variants, layers. Raises events only |

From the toolkit: `InteractiveViewer` (orbit, framing, clicks), `InteractiveViewerPart`, `EventBus`,
`MotionEase`, the UI theme, dynamic resolution. The toolkit has no revolve or sweep mesh function, so
`solid_sweep.gd` is new here, and moves to the toolkit when a second game wants it.

**Part ids are the contract.** `tokamak.magnets.toroidal` names the node, its knowledge entry and the thing
an answer can point at.

## Tokamak parts

Outside in, which is also the order they come off:

| Id | ITER | Comes out |
|---|---|---|
| `cryostat` | 29 m wide, 29 m tall steel vacuum flask | body down, lid up |
| `magnets.poloidal` | 6 rings, 8 to 24 m across | up or down, by which half they sit in |
| `magnets.toroidal` | 18 D-shaped coils, about 17 x 9 m | straight out, each along its own radius |
| `magnets.solenoid` | 6 stacked modules, 12 x 4 m | up |
| `vessel` | double-walled D-shaped ring | sectors, outward |
| `blanket` | 440 wall blocks | outward with their sector |
| `divertor` | 54 cassettes at the bottom | down |
| `plasma` | 6.2 m major radius, 2 m minor, 840 m³ | stays |

Variants: **ITER** (6.2 m, superconducting), **SPARC** (1.85 m and 12.2 T: stronger magnets, so far
smaller), **spherical, like NSTX-U** (0.94 m, aspect ratio 1.7: a cored apple). Where a published number is
missing, the spec marks it `estimated`, and the panel says so.

Clicking one part pulls it out alone. `PASSES_THROUGH` in the builder says what each part meets on its way
out; those fade and stop taking clicks until it is back.

## Milestones

| | What | Done when |
|---|---|---|
| `tokamak-scene` | Hall, ITER, plasma, slider, click a part, three variants | You can take it apart and swap designs; tests and frame time recorded |
| `lhc-dipole` | The second exhibit on the same parts | No change needed in `machine/` |
| [`build-walk-run`](build-walk-run.md) | Build it from the plasma out; walk in it, with a person for scale; parts that work, with pause | See its plan |
| [`follow-the-power`](follow-the-power.md) | A wall socket traced back to the plasma, the power plant, other energy sources, one design turned into another, sound cues | See its plan |
| `machine-detail` | Ports, bolts, cooling pipes, supports, modelled in Blender per part | Side-by-side pictures for you to pick from |
| `headset` | OpenXR, hands grab and pull parts, a panel you can read in there | 90 fps held in the Pico 4 with the ITER variant fully apart |

`tokamak-scene` is done. `build-walk-run` and `follow-the-power` came next because you asked for them (2026-12-25);
`lhc-dipole` follows, to test the structure while it is still cheap to change. `headset` can start any time after `tokamak-scene`.

## Frame time

Measured 2026-12-25 with `tools/perf/exhibit_probe.tscn`: 1920x1080 window, RTX 3080, vsync off, camera
circling once in 5 s, nothing else running from the job queue. The target is 11.1 ms (90 fps).

| ITER | Average | 99% of frames under | Slowest frame | GPU |
|---|---|---|---|---|
| Closed | 1.53 ms | 2.21 ms | 3.32 ms | 1.14 ms |
| As it opens, cut away | 1.49 ms | 1.61 ms | 1.98 ms | 1.12 ms |
| Fully apart | 1.49 ms | 1.56 ms | 2.06 ms | 1.12 ms |
| With the power plant | 1.67 ms | 2.45 ms | 4.22 ms | 1.27 ms |
| Wall blocks picked, four parts ghosted | 1.76 ms | 1.83 ms | 2.24 ms | 1.39 ms |
| On foot in the chamber | 2.12 ms | 2.45 ms | 2.78 ms | 1.74 ms |
| Halfway to fission, both machines there | 1.63 ms | 2.02 ms | 2.26 ms | 1.26 ms |
| As it opens, no reflections | 1.20 ms | 1.41 ms | 1.71 ms | 0.82 ms |

The other three designs average 1.36 to 1.58 ms, and 1.73 at most with the plant (spherical, 99% under 2.16). The
slowest single frame was 8.73 ms (ITER, its toroidal magnets drawn at work).
At most 204 draw calls and 549,000 primitives. Dynamic resolution never had to step down.

**Another machine** is built on a worker thread while the one on show stays up (`MachineYard`, `BuiltExhibit`). It
is ready after 1.0 to 1.3 s, no frame meanwhile takes over 11.7 ms, and the one in which it appears takes 27 to
38 ms. That frame is over the target, as is making the parts solid for the first walk (0.14 s, in one go).

So there is room for far more detail (`machine-detail`). Not measured: the headset, which draws several
times as many pixels, once per eye.

## Found while building, not done

- **Small flaws in the picture**: slight shadow banding inside the outer shell close up, and a faint vertical
  line on the closed shell near the cutaway's edge.
- **Exported builds** need an export filter for the knowledge `.md` files, which Godot leaves out.
- **Drawn from proportion, not from a source** (marked `estimated` in the spec): ITER's coil outline, wall and
  shell thicknesses, ring positions and cryostat; most of SPARC's build beyond its plasma, field and coil
  counts; the spherical design apart from its field and current.

## Open questions

Nothing here blocks work; each has a default in use.

1. **How far does the look go?** Default: engineering-model realism (clean steel, copper, no grime).
   Alternative: a lived-in facility, which costs a modelled hall and roughly doubles `machine-detail`.
2. **What does the LHC exhibit show?** Default: one dipole at full size. Alternative: a detector such as
   ATLAS, more spectacular and several times the parts.
3. **Scale in the headset.** Default: a table-top model you can grow to true size, since at true size a coil
   is 17 m tall and out of reach. Alternative: true size only.
