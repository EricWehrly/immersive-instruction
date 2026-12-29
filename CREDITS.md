# Credits

Third-party work in this project, with its licence. Add an entry in the same commit as the work.

## Libraries

- [Godot Engine](https://godotengine.org/license), MIT, Juan Linietsky, Ariel Manzur and contributors
- edub-toolkit (submodule), GUIDE and GUT (through the toolkit)

## Voice

- `voice/*.ogg`: the answers, rendered ahead of time with [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M)
  by hexgrad (Apache 2.0), voice `af_heart` (Apache 2.0). The model is not shipped. Its words are turned into
  sounds by [misaki](https://github.com/hexgrad/misaki) (Apache 2.0), without espeak-ng.

## Speech to text

Fetched by `tools/fetch_runtime.sh`, not kept in the repository.

- whisper.cpp (b5907), MIT, Georgi Gerganov and contributors, https://github.com/ggml-org/whisper.cpp
- The Whisper `base.en` model, MIT, OpenAI, as `ggml-base.en-q5_1.bin` from
  https://huggingface.co/ggerganov/whisper.cpp

## Pictures

- `hall/textures/scale_figure.png`: the figures from the Pioneer plaque, public domain. Designed by Carl
  Sagan and Frank Drake, artwork by Linda Salzman Sagan, via https://commons.wikimedia.org/wiki/File:Human.svg.
