# Immersive Instruction

Real machines you can take apart and ask questions of, at true size. Today: tokamaks (ITER, SPARC and a
spherical design) and a fission plant. Made with Godot 4.8.

[![Play in your browser](https://img.shields.io/badge/%E2%96%B6%20Play-in%20your%20browser-2ea44f?style=for-the-badge)](https://ericwehrly.github.io/immersive-instruction/)
[![Download for Windows](https://img.shields.io/badge/Download-Windows-0969da?style=for-the-badge)](https://github.com/EricWehrly/immersive-instruction/releases/latest)

![A tokamak built one part at a time](docs/media/build-steps.gif)

| Take it apart | Follow the power back |
|---|---|
| ![ITER pulled apart](docs/media/take-apart.jpg) | ![From the wall socket back to the machine](docs/media/power.jpg) |

## Using it

- Drag to look round, scroll to zoom, click a part to pull it out.
- The buttons on the right build it, take it apart, start it up, or walk you round it.
- Type a question and press Enter. Space pauses the machine, P pauses the voice.

## Browser and Windows

| | Browser | Windows download |
|---|---|---|
| Looks | simpler renderer: parts in front are hidden instead of faded | full |
| Typed questions | matched by words | by words, or by meaning if [Ollama](https://ollama.com) is running with `all-minilm` |
| Speaking a question (hold V) | not yet | yes, offline (whisper.cpp) |

## Building it

`bash tools/setup.sh`, then `bash tools/release.sh`. The toolkit submodule (`lib/edub-toolkit`) is a private
repository, so a fresh public clone cannot build yet.

Design: [docs/gdd.md](docs/gdd.md). Order of work: [docs/roadmap.md](docs/roadmap.md).
Credits: [CREDITS.md](CREDITS.md).
