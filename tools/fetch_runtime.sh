#!/bin/bash
# Fetches the speech-to-text program and model that run beside the game into runtime/ (safe to re-run).
# Each file is from its project's own release, under 100 MB, and checked against the hash below.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
runtime="${IMMERSIVE_RUNTIME:-$PWD/runtime}"
mkdir -p "$runtime/downloads" "$runtime/models"
# Godot must not import what is in here.
touch "$runtime/.gdignore"

WHISPER=b5907

fetch() { # url file sha256
    local url="$1" file="$2" sha="$3"
    if [ -f "$file" ] && echo "$sha *$file" | sha256sum --check --status; then
        return
    fi
    echo "fetching $url"
    curl --fail --location --silent --show-error --user-agent agent --output "$file.part" "$url"
    if ! echo "$sha *$file.part" | sha256sum --check --status; then
        echo "wrong hash for $url" >&2
        exit 1
    fi
    mv "$file.part" "$file"
}

zip="$runtime/downloads/whisper-$WHISPER-bin-x64.zip"
fetch "https://github.com/ggml-org/whisper.cpp/releases/download/$WHISPER/whisper-bin-x64.zip" \
    "$zip" ecca07b277d943e9b9f4712856a144b857271a6b333104e511e1988e80db582b
if [ ! -d "$runtime/whisper" ]; then
    rm -rf "$runtime/whisper.part"
    unzip -q "$zip" -d "$runtime/whisper.part"
    mv "$runtime/whisper.part" "$runtime/whisper"
fi

fetch "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en-q5_1.bin" \
    "$runtime/models/ggml-base.en-q5_1.bin" 4baf70dd0d7c4247ba2b81fafd9c01005ac77c2f9ef064e00dcf195d0e2fdd2f
echo "runtime ready in $runtime"
