#!/usr/bin/env bash
# Screenshots of the exhibit into screenshots/. Usage: exhibit_shots.sh [shot...]
set -u
cd "$(dirname "$0")/../.." || exit 1
source .envrc
shots=("$@")
[ ${#shots[@]} -gt 0 ] || shots=(iter_start iter_apart iter_assembled sparc_start spherical_start iter_close iter_selected iter_blanket
	iter_run-plasma iter_run-magnets.toroidal iter_run-magnets.solenoid iter_run-magnets.poloidal
	iter_run-blanket iter_run-divertor spherical_run-plasma spherical_run-blanket iter_paused
	iter_build_1 iter_build_2 iter_build_4 iter_build_8 spherical_build_3 sparc_build_5
	iter_figure sparc_figure iter_walk_hall iter_walk_magnets iter_walk_chamber sparc_walk_chamber
	spherical_walk_chamber)
# Without this Godot imports every screenshot as a texture.
mkdir -p screenshots && touch screenshots/.gdignore
status=0
for shot in "${shots[@]}"; do
	EXHIBIT_SHOT="$shot" CAPTURE_SETUP_SCRIPT=res://tools/capture/exhibit_shot.gd \
		screenshot.sh res://scenes/main.tscn "screenshots/$shot.png" 10 || status=1
done
exit $status
