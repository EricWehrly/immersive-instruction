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

## Milestones

| | What | Done when |
|---|---|---|
| `tokamak-scene` | Hall, ITER, plasma, slider, click a part, three variants | You can take it apart and swap designs; tests and frame time recorded |
| `lhc-dipole` | The second exhibit on the same parts | No change needed in `machine/` |
| `how-it-works` | Layers: field lines, coil currents, a particle's path, the pulse from start to finish | Each layer answers one written question |
| `machine-detail` | Ports, bolts, cooling pipes, supports, modelled in Blender per part | Side-by-side pictures for you to pick from |
| `headset` | OpenXR, hands grab and pull parts, a panel you can read in there | 90 fps held in the Pico 4 with the ITER variant fully apart |

`tokamak-scene` first, `lhc-dipole` second because it tests the structure while it is still cheap to
change. `headset` can start any time after `tokamak-scene`.

## Open questions

Nothing here blocks work; each has a default in use.

1. **How far does the look go?** Default: engineering-model realism (clean steel, copper, no grime).
   Alternative: a lived-in facility, which costs a modelled hall and roughly doubles `machine-detail`.
2. **What does the LHC exhibit show?** Default: one dipole at full size. Alternative: a detector such as
   ATLAS, more spectacular and several times the parts.
3. **Scale in the headset.** Default: a table-top model you can grow to true size, since at true size a coil
   is 17 m tall and out of reach. Alternative: true size only.
