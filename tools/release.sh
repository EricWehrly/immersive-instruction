#!/usr/bin/env bash
# Builds what is published: build/immersive-instruction-windows.zip and build/web/.
# --pages also commits build/web to the gh-pages branch of origin.
set -euo pipefail
cd "$(dirname "$0")/.."
source .envrc

mkdir -p build/windows build/web
# Godot must not import what it built.
touch build/.gdignore
rm -rf build/windows/* build/web/* build/*.zip

godot.sh --headless --export-release Windows build/windows/immersive-instruction.exe
godot.sh --headless --export-release Web build/web/index.html
# Godot can exit 0 from an export that wrote nothing.
test -s build/windows/immersive-instruction.exe
test -s build/web/index.pck

mkdir -p build/windows/runtime
cp -r runtime/whisper runtime/models build/windows/runtime/
cp CREDITS.md build/windows/
(cd build/windows && powershell -NoProfile -Command "Compress-Archive -Path * -DestinationPath ../immersive-instruction-windows.zip")

if [ "${1:-}" = "--pages" ]; then
    url="$(git remote get-url origin)"
    site="$(mktemp -d)"
    git -C "$site" init -q -b gh-pages
    if git ls-remote --exit-code --heads "$url" gh-pages >/dev/null; then
        git -C "$site" fetch -q --depth 1 "$url" gh-pages
        git -C "$site" reset -q --soft FETCH_HEAD
    fi
    cp build/web/* "$site"
    # Stops Pages from running the files through Jekyll.
    touch "$site/.nojekyll"
    git -C "$site" add -- .nojekyll index.*
    git -C "$site" commit -qm "Web build of $(git rev-parse --short HEAD)"
    git -C "$site" push -q "$url" gh-pages
    rm -rf "$site"
fi
