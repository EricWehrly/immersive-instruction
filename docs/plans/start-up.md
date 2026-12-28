# Starting it up

Part of [`take-apart`](take-apart.md); commits cite `[take-apart]`. Listed in the [roadmap](../roadmap.md).

A fifth mode, **Start up**, where the visitor is the one at the switches. Each switch is one step, and what it
does is seen on the machine: the working drawing of the part it wakes, then the plasma, the heat, the steam and
the turbine.

## The steps

Times are how long the real thing takes; here each takes seconds.

| Switch | What it does | Seen | Source |
|---|---|---|---|
| Pump out the vessel | Takes the air out, then the walls are baked and cleaned with a glow discharge | the vessel | [TFTR conditioning](https://www.osti.gov/biblio/6755741) |
| Cool the magnets | Liquid helium takes the coils to 4 K. ITER: up to 30 days at 1 K an hour | the cryostat | [ITER magnet summary](https://snf.ieeecsc.org/files/ieeecsc/slides/ST284.pdf) |
| Toroidal field on | Current in the D-shaped coils | field round the ring | [Mueller, start-up](https://nstx.pppl.gov/DragNDrop/Operations/Physics_Operations_Course/1%20Mueller_PHYSOPS_Start-up.pdf) |
| Charge the solenoid | Stores the swing that will drive the current | the solenoid | same |
| Puff in the gas | A little hydrogen fuel | the vessel | same |
| Break it down | The solenoid swings, the gas avalanches into plasma in thousandths of a second | the plasma appears | same |
| Hold its shape | The outer coils place the plasma while the current ramps up | outer coils | same |
| Heat it | Beams and microwaves | heat in the blanket | [EFDA, how to operate](https://www.ifpilm.pl/en/media/gallery/18-news/swiatowe/444-how-to-operate-a-tokamak) |
| Open the steam | The blanket's heat makes steam, the turbine turns | steam and turbine | `estimated`: no tokamak has done it |

A switch whose turn has not come says what it is waiting for and stays off. Switching one off takes down
everything after it.

Built: `hall/start_up.gd` holds the switches and `ui/start_up_block.gd` shows them.

## Decided by default

- Tokamak designs only. The fission core has its own order and waits.
- The switches are on the side panel.
- Built on what is there: the parts' working drawings, the plant and the narrator.

## Open questions

| Question | Default | Cost |
|---|---|---|
| Switches on the panel, or a control desk standing in the hall that you click while flying? | Panel | A desk needs a modelled console and click targets, and is where VR ends up |
| Out of order: refuse with the reason, or let it fail (quench, disruption)? | Refuse | Failures need their own effects and sourced explanations |
| Start up the fission reactor too? | Later | A second sourced sequence |
