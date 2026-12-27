#!/bin/bash
# Setup for a fresh checkout (safe to re-run): links the toolkit addons into addons/,
# fetches the speech programs, imports the project once (class names resolve only after that), then installs
# the toolkit's git hooks.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

git submodule update --init lib/edub-toolkit
# Speech to text: whisper.cpp and its model, into runtime/.
bash tools/fetch_runtime.sh
bash lib/edub-toolkit/addons/edub_toolkit/sh/link-addons.sh
# shellcheck disable=SC1091
source .envrc
ETK_GODOT_LOG_TAG=import godot.sh --headless --editor --import --quit
bash lib/edub-toolkit/addons/edub_toolkit/sh/install-hooks.sh

echo "immersive-instruction setup done. Next: source .envrc, then verify.sh and test.sh."
