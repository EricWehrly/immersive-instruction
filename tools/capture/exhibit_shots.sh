#!/usr/bin/env bash
# Screenshots of the exhibit into screenshots/. Usage: exhibit_shots.sh [shot...]
set -u
cd "$(dirname "$0")/../.." || exit 1
source .envrc
shots=("$@")
[ ${#shots[@]} -gt 0 ] || shots=(iter_start iter_apart iter_assembled sparc_start spherical_start iter_close iter_selected iter_blanket \
	iter_run-plasma iter_run-magnets.toroidal iter_run-magnets.solenoid iter_run-magnets.poloidal \
	iter_run-blanket iter_run-divertor spherical_run-plasma spherical_run-blanket iter_paused)
# Without this Godot imports every screenshot as a texture.
mkdir -p screenshots && touch screenshots/.gdignore
status=0
for shot in "${shots[@]}"; do
	EXHIBIT_SHOT="$shot" CAPTURE_SETUP_SCRIPT=res://tools/capture/exhibit_shot.gd \
		screenshot.sh res://scenes/main.tscn "screenshots/$shot.png" 10 || status=1
done
exit $status
