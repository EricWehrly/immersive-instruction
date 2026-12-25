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
| Closed | 1.61 ms | 2.15 ms | 4.86 ms | 1.18 ms |
| As it opens, cut away | 1.64 ms | 2.41 ms | 3.47 ms | 1.17 ms |
| Fully apart | 1.63 ms | 2.49 ms | 5.09 ms | 1.15 ms |
| With the power plant | 1.79 ms | 2.69 ms | 3.48 ms | 1.32 ms |
| Wall blocks picked, four parts ghosted | 1.94 ms | 3.53 ms | 7.99 ms | 1.45 ms |
| On foot in the chamber | 2.25 ms | 3.03 ms | 5.39 ms | 1.83 ms |
| Halfway to fission, both machines there | 1.71 ms | 2.37 ms | 4.89 ms | 1.30 ms |
| As it opens, no reflections | 1.42 ms | 2.27 ms | 2.71 ms | 0.83 ms |

The other three designs average 1.46 to 1.83 ms, and 2.00 at most with the plant (spherical, 99% under 4.43). Two
single frames came near or over the target: 10.56 ms (spherical with the plant) and 11.69 (fission as it opens).
At most 204 draw calls and 549,000 primitives. Dynamic resolution never had to step down.

**A new machine stops the picture for most of a second** while it is built: 0.84 s for fission beside ITER here,
and 0.6 to 0.8 s of building alone for each tokamak. Making the parts solid for the first walk takes 0.17 s.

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
