# Immersive Instruction: design

> **Status:** draft v0.1, 2026-12-24. Canonical design. Your original words: [seeds/idea.md](seeds/idea.md),
> [seeds/conversation.md](seeds/conversation.md). *(assumed)* marks what you have not confirmed.
> Order of work: [roadmap.md](roadmap.md). Choices made: [decisions.md](decisions.md).

## Pitch

Stand in front of a real machine, pull it apart, and ask it questions.

## What you do

1. **Trace the power.** The way it opens: a wall socket with a joule monitor plugged in, followed back through
   generator, turbine, steam and wall blocks to the plasma. The same monitor shows a battery, a diesel
   generator, a fission reactor and the Hoover Dam.
2. **Build it.** The plasma alone, then one part at a time, each answering the problem the last one left.
3. **Take it apart.** Pull one part, one layer, or everything; put it back.
4. **Walk in it.** On foot at life size: the hall floor, among the magnets, inside the plasma chamber.
5. **Watch it run.** Every part shows what it does, and all of it pauses and picks up where it stopped.
6. **Vary it.** Turn one design into another part by part (ITER, SPARC, spherical, a fission reactor), and hear
   why each part changed.
7. **Ask.** Type, later speak; the answer comes from a knowledge base, later spoken, and the machine shows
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
  because the core is too hot to give off visible light. Anything drawn for teaching (field lines, currents,
  neutrons) shows with the part it belongs to, and is labelled as a drawing.
- A person stands by the machine for scale, except when you are the person.
- The power plant around the reactor is plain grey, can be hidden, and does not come apart. The reactor is
  always there to look at alone.
- Sound: every moment that should be heard plays a named cue; the sounds themselves come later.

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

Mouse and keyboard now. From outside: drag, scroll and click. On foot: WASD, Shift to run, Ctrl to crouch,
a click to ask what something is, Backspace to leave. Space pauses the machine in both.

The headset next: grab a part and pull it out by hand. Both raise the same events,
so an exhibit never knows which was used.
