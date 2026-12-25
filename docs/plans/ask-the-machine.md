---
id: ask-the-machine
type: feature
parent: docs/roadmap.md
status: planned
---

# Ask the machine

Second half of the project: a question in, an answer from the knowledge base out, all offline. Typed first,
then spoken.

## First requirement: typed question, written answer

```
question -> find entries -> enough to answer? -- yes -> small model words it -> answer + its sources
                                   |                                             + points at the part
                                   no -> "I don't know that yet" + a line in the gap log
```

**Knowledge base.** One markdown file per entry in `addons/immersive_instruction/knowledge/<exhibit>/`:
frontmatter with `id` (the part id where there is one), `title`, `asks` (questions it answers, in plain
words), `sources` (links); then one to three short paragraphs. The panel you see on clicking a part shows
the same entry, so there is one text to keep right.

**Finding entries.** Word search over title, `asks` and body, in GDScript, with no model at all. Moves to
an embedding model only if the test questions show it missing too much.

**The gap decision is made outside the model.** Small models would rather invent than decline, so:
1. no entry scores high enough: a gap, and the model is never called;
2. otherwise the model gets only the found entries and must return the ids it used, or `gap`, in a fixed
   shape enforced by a grammar;
3. an answer that cites nothing, or an id it was not given, or a number that is not in those entries, is a gap.

**Gap log.** `user://knowledge_gaps.jsonl`: the question, the time, the exhibit and selected part, the
nearest entries and why it was refused. **Patching from outside** is a session like this one reading the
log, writing the missing entries with sources, and adding each question to the tests.

**Test set.** About 60 questions before any model is chosen: 40 answerable, 20 not (half close misses such
as "how much did ITER's cryostat cost?"). Pass: no invented answers on the 20, at least 36 of the 40.
The smallest model that passes wins.

## Which small model

| Candidate | Licence | Why |
|---|---|---|
| Qwen3.5 0.8B, 2B, 4B | Apache 2.0 | Three sizes of one family: find the smallest that passes |
| Gemma 4 E2B | Apache 2.0 | The comparison from another maker |
| `qwen2.5:7b`, already in your Ollama | Apache 2.0 | Lets the pipeline be built before anything is downloaded |

## What runs it

[NobodyWho](https://github.com/nobodywho-ooo/nobodywho) is a Godot 4.5+ plugin that covers the whole half:
language model (llama.cpp), Whisper, and speech with Pocket TTS, Supertonic or Kokoro. Desktop and Android.

- **Licence:** EUPL-1.2. Using it in a project of any licence is allowed; changes to the plugin itself must
  be shared.
- **The catch:** the prebuilt download includes espeak-ng (GPL-3.0) for Kokoro. Shipping that would put GPL
  terms on what we distribute. Kokoro runs without it (see Voice, below), so what is left to settle is how: a
  build of the plugin that takes ready-made pronunciations, or Kokoro's ONNX file through a small runtime of
  its own.
- **Not covered:** Phonon, Ming, Qwen3-TTS and VoxCPM2. Picking one of those means a second runtime, for
  speech only.
- **Browser:** no web build listed, so the browser route would be Transformers.js, later.

Fallback: `llama-server` (MIT) as a separate program the game starts and talks to.

## Then: voice

- **In:** Whisper (MIT), `base.en` or `small.en` to start; `large-v3-turbo` if accents or jargon need it.
  Hold a key to talk; in the headset, hold a button. No always-on listening.
- **Out:** Kokoro 82M, your pick by ear ([what was compared, and how it runs here](../research/text-to-speech.md)). Speech starts on the
  first finished sentence, so the wait is one sentence, not the whole answer.
- **Target:** first sound within 1.5 s of letting go of the key *(assumed)*.
- **Words it cannot know:** tokamak, ITER, divertor and the like get a hand-written pronunciation. Kokoro's own
  dictionary covers the rest: all 1,013 words of today's tokamak entries, with only two more added by hand.
  So espeak-ng, the GPL part, is not needed.

## Milestones

| | What | Needs |
|---|---|---|
| `knowledge-base` | Entry format, about 40 tokamak entries with sources, search, the test questions | nothing |
| `ask-typed` | The question box, the gap rules, the gap log, the smallest passing model | your OK to download models |
| `ask-spoken` | Whisper in | `ask-typed` |
| `answer-spoken` | Kokoro reads the answer out | `ask-typed`; your pick among its voices |
| `show-me` | The answer pulls out and lights the part it is about | `ask-typed`, `take-apart` |

## Open questions

1. **Which of Kokoro's voices?** Five are recorded reading our own lines. Default: Heart, which its maker
   grades best.
2. **When it does not know, may it answer from the model's own memory, marked as unchecked?** Default: no,
   as you asked: admit it and log it.
