# Immersive Instruction: design

> **Status:** draft v0.1, 2026-12-24. Canonical design. Your original words: [seeds/idea.md](seeds/idea.md),
> [seeds/conversation.md](seeds/conversation.md). *(assumed)* marks what you have not confirmed.
> Order of work: [roadmap.md](roadmap.md). Choices made: [decisions.md](decisions.md).

## Pitch

Stand in front of a real machine, pull it apart, and ask it questions.

## What you do

1. **Look.** The whole machine, at true scale, running.
2. **Take it apart.** Pull one part, one layer, or everything; put it back.
3. **Vary it.** Change the design (ITER, SPARC, spherical) and see what had to change with it.
4. **Ask.** Type, later speak; the answer comes from a knowledge base, later spoken, and the machine shows
   the part being talked about.

No score, no failure, no quiz *(assumed)*.

## Exhibits

| Exhibit | Shows | Why this one |
|---|---|---|
| Tokamak | The whole machine, three real designs | Your first subject |
| LHC main dipole | One 15 m magnet, cut open | The LHC is 27 km around, and 1,232 of these make up most of it. One is where the physics is, at a size you can walk around *(assumed)* |

They share one structure: a machine is a tree of named parts, and each part has geometry, a way out, and a
knowledge entry. If the dipole needs code the tokamak did not, that structure is wrong.

**Tokamaks are not theoretical.** Many have run: JET made 69 MJ in one shot, and WEST held a plasma for 22
minutes. What nobody has shown is one that gives back more energy than the whole plant uses. The exhibit
says so plainly, and every number in it has a source.

## Look

- True dimensions in metres, one unit per metre. Real materials: brushed steel, copper, painted structure.
- A dark hall with a few strong lights, so the metal reads and the plasma glows.
- The plasma is drawn as it looks to a camera: a glowing pink edge around a core that is nearly invisible,
  because the core is too hot to give off visible light. Anything drawn for teaching (field lines, colour by
  temperature) is a layer you switch on, and is labelled as a drawing.

## Frame rate

| Where | Target | Held by |
|---|---|---|
| Desktop | 90 fps at 1080p on the RTX 3080 *(assumed)* | the toolkit's dynamic resolution |
| Headset | 90 fps or more | the toolkit's headset frame rate, already automatic |

Dynamic resolution only saves pixel shading. Geometry, draw calls and shadows are held by budget instead:
repeated parts share one mesh, and the scene is built and measured against the headset from the start.
Speech and language models share the GPU with the picture, so a model that runs on the CPU is worth more
here than its quality alone suggests.

## Input

Mouse and keyboard now. The headset next: grab a part and pull it out by hand. Both raise the same events,
so an exhibit never knows which was used.
