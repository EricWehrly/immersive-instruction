# Text to speech: options

For [ask-the-machine](../plans/ask-the-machine.md). Checked 2026-12-24. Licences, "gated" status and
parameter counts were read from each Hugging Face model page. **Nobody has listened to anything yet, and
nothing has been downloaded.**

Score: [Artificial Analysis](https://artificialanalysis.ai/text-to-speech/leaderboard/provider-voice/open-weights)
blind listening votes between models using their own voices, higher is better. Its
[speech explorer](https://artificialanalysis.ai/text-to-speech/speech-explorer) lets you compare many of
these side by side.

## Free to ship

| Model | Score | Licence | Runs on | Listen |
|---|---|---|---|---|
| **Ming-3.0-tts 0.5B** (Ant Group) | 1175 | MIT | GPU; memory and speed not published. 1.5B parameters with its audio parts | [samples](https://nomorecoding.github.io/Ming-3.0-tts/#listen) |
| **Phonon 31M English** (Gradium) | 1105 | Apache 2.0, voices too | CPU: 26x real time on one MacBook M5 core, first sound in 5 ms. 65 MB file. Also in a browser | [samples](https://gradium.ai/blog/release-phonon-open-weight), [try it in your browser](https://gradium.ai/demos/phonon-in-browser/) |
| **Kokoro 82M** | 1060 | Apache 2.0; skip its GPL helper, espeak-ng | CPU, browser | [samples](https://huggingface.co/hexgrad/Kokoro-82M/blob/main/SAMPLES.md), [try it](https://huggingface.co/spaces/hexgrad/Kokoro-TTS) |
| **Magpie 357M** (NVIDIA) | 1060 | NVIDIA Open Model License: free to use and ship on its terms, not a standard open licence | GPU: first sound in 9 ms on an RTX 4090. CPU: 2.7x real time | [try it](https://huggingface.co/spaces/nvidia/magpie_tts_multilingual_demo) |
| **Maya1 3.3B** | 1048 | Apache 2.0 | GPU with 16 GB: too big for the 3080 | [model page](https://huggingface.co/maya-research/maya1) |
| **Chatterbox Turbo** (Resemble) | 1021 (Chatterbox) | MIT; no longer maintained; adds an inaudible watermark | GPU | [samples](https://resemble-ai.github.io/chatterbox_turbo_demopage/) |
| **VoxCPM2 2B** (OpenBMB) | not rated | Apache 2.0 | GPU, about 8 GB: leaves no room for the picture | [samples](https://openbmb.github.io/voxcpm2-demopage/) |
| **Qwen3-TTS 0.6B** | not rated | Apache 2.0 | GPU | [try it](https://huggingface.co/spaces/Qwen/Qwen3-TTS) |
| **Pocket TTS 100M** (Kyutai) | not rated | Weights CC-BY 4.0 (credit them), behind a sign-in; code MIT | CPU: about 6x real time | [page](https://kyutai.org/pocket-tts) |
| **Supertonic 3** | not rated | Weights OpenRAIL-M, which carries use limits; code MIT; repo archived | CPU | [samples](https://supertonic3.github.io/) |

## Sound better, or known better, but not free to ship

| Model | Score | Why not |
|---|---|---|
| Fish Audio Drama 3 | 1281, the best | Its own licence: free under USD 500k revenue, and that condition passes to everyone who gets a copy. Too big for 10 GB as published. [Listen](https://huggingface.co/spaces/fishaudio/Drama-3) for the ceiling |
| Breeze TTS 2 | 1234 | Research and non-commercial only, its output included |
| Fish S2 Pro | 1101 | Research licence |
| Step Audio EditX | 1098 | Weights licence not stated |
| Voxtral TTS (Mistral) | 1095 | CC BY-NC: non-commercial, and that passes on |
| Phonon 40M | not listed | CC BY-NC. Only the 31M English one is open |

## Recommendation

Listen to **Ming** and **Phonon** first. Ming is the best-sounding one with an open licence. Phonon scores
70 points lower and runs on one CPU core, which matters when the GPU is drawing a headset at 90 fps.

Ming's own GPU needs are unpublished, so it needs a measurement before it is a real option: it would share
10 GB with the scene and a language model.

To settle it by ear on our own words: six sentences from the knowledge base ("Niobium-tin becomes
superconducting below 18 kelvin"), spoken by Ming, Phonon, Kokoro and Qwen3-TTS. That needs about 6 GB of
downloads from Hugging Face: Ming 3.0, Qwen3-TTS 2.5, Kokoro 0.4, Phonon 0.2.
