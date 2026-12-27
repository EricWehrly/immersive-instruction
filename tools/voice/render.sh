#!/bin/bash
# Records the spoken answers (those in RECORDED, or the entry ids given). Loads a model on the graphics
# card: start it through the machine's job queue with --gpu.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/../.."
# shellcheck disable=SC1091
source .envrc

mkdir -p logs
godot.sh --headless -s res://tools/voice/dump_prose.gd -- out=logs/voice_prose.json
"${KOKORO_PYTHON:-/f/tensor-envs/kokoro/Scripts/python.exe}" tools/voice/render_voice.py logs/voice_prose.json "$@"
