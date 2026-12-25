#!/usr/bin/env bash
# Screenshots of the power plant and the socket into screenshots/. Usage: plant_shots.sh [shot...]
set -u
cd "$(dirname "$0")/../.." || exit 1
source .envrc
shots=("$@")
[ ${#shots[@]} -gt 0 ] || shots=(station_outlet monitor_aa monitor_iter socket plant_high plant_eye station_generator
	station_turbine station_steam station_coolant station_blanket station_plasma sparc_high)
# Without this Godot imports every screenshot as a texture.
mkdir -p screenshots && touch screenshots/.gdignore
status=0
for shot in "${shots[@]}"; do
	PLANT_SHOT="$shot" CAPTURE_SETUP_SCRIPT=res://tools/capture/plant_shot.gd \
		screenshot.sh res://scenes/main.tscn "screenshots/$shot.png" 12 || status=1
done
exit $status
