#!/usr/bin/env bash
# Screenshots of the fission reactor and the design swaps into screenshots/. Usage: design_shots.sh [shot...]
set -u
cd "$(dirname "$0")/../.." || exit 1
source .envrc
shots=("$@")
[ ${#shots[@]} -gt 0 ] || shots=(fission_start fission_apart fission_core iter_spherical_3 iter_spherical_5 iter_spherical_8
	iter_spherical_true iter_fission_0 iter_fission_1 iter_fission_2 iter_fission_3 iter_fission_4 iter_fission_5
	iter_fission_6 iter_fission_7 iter_fission_8 iter_fission_9 iter_fission_10)
# Without this Godot imports every screenshot as a texture.
mkdir -p screenshots && touch screenshots/.gdignore
status=0
for shot in "${shots[@]}"; do
	DESIGN_SHOT="$shot" screenshot.sh res://tools/capture/design_shot.tscn "screenshots/$shot.png" 10 || status=1
done
exit $status
