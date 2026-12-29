---
id: ask-the-machine
type: feature
parent: docs/roadmap.md
status: in progress
---

# Ask the machine

Second half of the project: a question in, an answer from the knowledge base out, all offline. Typed first,
then spoken.

## First requirement: typed question, written answer

```
question -> sentence matcher: how well does -> 0.89 and over:  the entry, as written
            the best entry fit?                0.55 to 0.89:   "The closest I have", and two more to pick from
                                               under 0.55:     "I don't know that one" + a line in the gap log
```

No writing model. You chose this on 2026-12-26: it cannot invent, and it leaves the graphics card to the picture.

**Knowledge base.** One markdown file per entry in `addons/immersive_instruction/knowledge/<exhibit>/`:
frontmatter with `id` (the part id where there is one), `title`, `asks` (questions it answers, in plain
words), `sources` (links); then one to three short paragraphs. The panel you see on clicking a part shows
the same entry, so there is one text to keep right. 53 entries: the parts, the four designs and their
differences, fusion, fission, the power plant and the energy comparisons.

**Finding entries** (`ask/entry_matcher.gd`). all-MiniLM-L6-v2, 46 MB, on the processor, turns a text into a list
of numbers; two texts that mean much the same get much the same numbers (a likeness near 1). For each entry:

- A: the best likeness of the question to its title and `asks`;
- B: the best likeness to its sentences, each sent as "title: sentence";
- its rank is (A + B) / 2, plus 0.02 times its word search score (BM25, `ask/knowledge_search.gd`).

How sure it is, is the rank of the entry that comes first. The two cut-offs are `SURE` and `CLOSE` in
`ask/question_desk.gd`; adding many `asks` moves the ranks, so measure them again then.

A request for a thing by its title or one of its `called` names and nothing finer ("what is the solenoid?",
"show me the blanket") ranks 1: a bare name scores too low to be sure by likeness alone.

The entries' numbers are made at the first question and kept in `user://sentence_vectors.bin`, so after that only
new or reworded sentences go to the model. The first question ever takes about 4.5 s, the first after a start
under half a second, and the rest about 70 ms.

**"What does this do?"** A question with it, this or that is also asked with the title on show in its place, and the
surer of the two counts. On show means what the panel shows: the part chosen, the last answer, or the design.

**The box.** The answer takes the place of the part's text in the panel, so there is one thing to read. Choosing a
part brings its text back. A matcher that is not running is not a gap: the box says so and nothing is logged.

**Gap log.** `user://knowledge_gaps.jsonl`: the question, the time, how sure it was, the nearest entries, and the
design and entry on show. **Patching from outside** is a session like this one reading the log, writing the missing
entries with sources, and adding each question to the tests. "The closest I have" is not logged; logging those too
would show which entries need rewording, at the price of a longer log.

**Test sets.** `tests/ask/questions.json`: 60 questions, 40 answerable and 20 not (half close misses such as
"how much did ITER's cryostat cost?"). `questions_pointing.json`: 16 that say it or this, 14 answerable.

Two more sets were written without seeing the entries. Each was scored once before anything was changed for it,
then used to patch the entries, so only its first score is a fair one:
`questions_fresh.json` (41: 29 answerable, 12 not, after moving one that an entry did answer) and
`questions_third.json` (45: 27 answerable, 18 not).

`questions_reworded.json` is those three sets, each question asked eight other ways (1,314). `questions_unseen.json`
is 90 more (60 answerable, 30 not), written without seeing the entries or the added `asks`, and never read miss by
miss: keep it that way.
Run: `godot.sh --headless res://tools/ask/ask_eval.tscn -- questions=res://tests/ask/questions.json out=logs/ask.json`,
with Ollama running. The unit tests use a stand-in for the matcher and need nothing.

## Results: many more `asks`

Each entry gained about 20 `asks`, other ways of asking and of saying its facts, written from the entries and the
misses on the reworded questions. Phrasings with a bare "it" or "this" were left out: they fit every entry.

The 60 answerable unseen questions, through `ask_eval`:

| | Few `asks`, cuts 0.82 / 0.65 | Many, cuts 0.89 / 0.55 |
|---|---|---|
| Right entry first | 57% | 73% |
| In the first three | 80% | 92% |
| A right entry on show | 30% | 85% |
| Wrongly "I don't know" | 68% | 10% |
| Shown as sure, wrong | 1 | 0 |
| 30 gaps declined | 70% | 43% |

On the reworded third set a right entry is on show for 91% (65% before). The price of the looser `CLOSE` is that about
half of what cannot be answered gets a "closest" entry. Stricter (0.745) declines 8 gaps in 10 and shows a right entry
for only 37% of the unseen questions. Looser is the default *(decided by default)*.

Both the questions and the `asks` were written by Claude, so real visitors will probably do worse.

## Results: the sentence matcher, before the added `asks`

First, each set on the entries as they stood before that set was used to patch them:

| Set | Right entry first | In the first three |
|---|---|---|
| `questions.json` | 38 of 40 | 40 of 40 |
| `questions_fresh.json` | 24 of 29 | 28 of 29 |
| `questions_third.json` | 22 of 27 | 26 of 27 |

On the third set. The cut-offs were picked after seeing all three sets, so this flatters them a little:

| Best rank | What the box shows | 27 answerable | 18 gaps |
|---|---|---|---|
| 0.82 and over | the entry | 11, all right | 0 |
| 0.65 to 0.82 | the closest, and two more | 8 right first, 4 right among the three, 1 wrong | 3 |
| under 0.65 | "I don't know that one" | 3 wrongly | 15 |

Being sure by the single best likeness of any line instead (cut-offs 0.79 and 0.605) showed 6 as sure and wrongly
declined 5, with the same 3 gaps.

Beside `qwen2.5:7b` on the same set: the right entry is on show for 23 of 27, against 18 right answers; 3 of 18 gaps
get a "closest" entry, against none. The two are not quite the same measure, since an entry on show still has to be
read to find the answer.

In the exhibit today, on today's entries. These questions have all been used for patching, so read it as a check that
nothing broke, not as a score:

| Set | Sure and right | Sure, wrong | Closest, right first | Closest, right among three | Closest, wrong | Wrongly "I don't know" | Gaps: sure, closest, "I don't know" |
|---|---|---|---|---|---|---|---|
| `questions.json` | 31 | 0 | 9 | 0 | 0 | 0 | 1, 11, 8 |
| `questions_fresh.json` | 19 | 1 | 9 | 0 | 0 | 0 | 1, 5, 6 |
| `questions_third.json` | 14 | 0 | 11 | 2 | 0 | 0 | 1, 9, 8 |
| `questions_pointing.json` | 9 | 0 | 5 | 0 | 0 | 0 | 0, 2, 0 |

Known misses, all shown as if sure: "Why does water go in the fission reactor if it's supposed to get hot? Wouldn't
it just boil away?" gives fission in general; three gaps get a near entry (who made the steam turbine here, the critical
current of SPARC's tape, litres of diesel to a gram of fusion fuel).

Without the title in place of "it", 3 of the 14 pointing questions found their entry first (before the added `asks`);
with it, 14.

Two extra checks for the gaps, a duplicate-question model and a reading model (82 MB each), gained too little and
were deleted.

## Before it: a writing model

Kept for what it taught. The code is at `fe77435` (`answer_model.gd`, `answer_check.gd`): word search picked five
entries, the model answered from one of them, and a rule threw out any number or name not in that entry.

An answer is right when it cites an entry that holds the answer and has the words expected, so a true answer
that leaves out the number counts as wrong.

`qwen2.5:7b` (4.7 GB, graphics card), as the form of asking changed:

| Form | Right of 40 | Wrong | Refused | Gaps kept of 20 | Invented |
|---|---|---|---|---|---|
| copy the sentence that says it | 17 | 0 | 23 | 20 | 0 |
| point at a numbered sentence and answer | 37 | 3 | 0 | 16 | 4 |
| the same, naming first what is wanted | 34 | 3 | 3 | 18 | 2 |
| two calls, verdict before the answer | 32 | 2 | 6 | 20 | 0 |
| two calls, verdict after the answer | 32 | 3 | 5 | 20 | 0 |
| the same, entries reworded where they failed | 37 | 3 | 0 | 20 | 0 |
| the same, told to give reasons and numbers | 35 | 3 | 2 | 20 | 0 |
| the same, each entry's first sentence naming its subject | 38 | 0 | 2 | 20 | 0 |
| **the same, "told" allowed when a part is missing (final)** | **37** | 2 | 1 | **20** | **0** |

Those 40 were tuned on, so the fair test is a question it has not met. First score of each unseen set, before
anything was changed for it:

| Unseen set | Right | Wrong | Refused | Gaps kept | Invented |
|---|---|---|---|---|---|
| second, strict verdict | 15 of 27 | 4 | 8 | 12 of 13 | 1 |
| **third, final form** | **18 of 27** | 3 | 6 | **18 of 18** | **0** |

So `qwen2.5:7b` does **not** pass yet on new questions: 67%, against a mark of 90%. What it says can mostly be
trusted; it says "I don't know" too often. A typical answer takes 1.0 s and the slowest took 1.8 s, with the
graphics card to itself. Beside another job that filled the card's memory, one short reply took over a minute.

Of the third set's 9 misses, 3 were the word search, 1 the check for known words, 2 the model refusing with the
right entry in hand, 1 left out half the answer, and 2 were true answers that the expected words did not allow
for. Each was then patched in the entry, the search or the label. The model has not been rerun since, so there is
no score for the entries as they now stand.

**Read the answers, not only the score.** It checks the entry and a few words, so it cannot see a wrong reason or a
right number on the wrong thing. By eye, two that slipped past the rule check: "ITER's vacuum vessel is about 29
metres across" (that is the flask round it), and fusion's waste safe in "50 to 100 years" (the entry meant up to
150). Both came from a loosely worded entry.

How much of the entry the second call is given (68 answerable and 32 gaps, strict verdict):

| Given | Right | Wrong | Refused | Invented |
|---|---|---|---|---|
| **the whole entry** | **56** | 2 | 10 | 0 |
| only the paragraph | 48 | 5 | 15 | 1 |
| the whole entry, the sentence marked | 42 | 5 | 21 | 0 |

| Other models | Size | Where | Outcome |
|---|---|---|---|
| SmolLM2-135M-Instruct Q4_0 | 92 MB | processor | 5 of 40 right, 6 of 20 invented, 22 replies never finished. Deleted |
| ms-marco-MiniLM-L6-v2 reranker Q8 | 25 MB | processor | Its scores barely tell an answer from a miss, worse than the word search. Deleted |
| jina-reranker-v1-turbo-en Q8 | 42 MB | processor | The same, at 0.3 s a question. Deleted |

What the failures taught: an entry has to state a fact in one sentence that stands by itself, with its number
in it. Most refusals were cured by rewording an entry, not by a rule.

## If the guide should word its own answers

A writing model could sit on top of the matcher later; you want it in the matcher's size range, about 45 MB, and the
work goes into the entries first. None that small is known to do it: the one tried under 100 MB failed (SmolLM2-135M,
above). The larger ones looked up, all Apache 2.0, sizes from Hugging Face on 2026-12-25; none is downloaded without
your yes:

| Candidate | Q4_K_M | Why |
|---|---|---|
| Qwen3.5-2B | 1.28 GB | First to try: small enough for the processor, leaving the graphics card to the picture |
| Qwen3.5-0.8B | 0.53 GB | Only if 2B passes with room to spare |
| Gemma 4 E2B | 3.11 GB | Only if 2B fails; another maker, more than twice the size |
| `qwen2.5:7b` | 4.7 GB | Already in your Ollama. Passes only on questions it was tuned on, and takes 6.6 GB of the graphics card's 10 |

Ruled out unseen: Gemma 3 270M and 1B (not an open licence), LFM2.5 (its own licence), StartLux
(non-commercial).

## What runs it

**Now:** the Ollama already on this machine, with `all-minilm`, at `http://127.0.0.1:11434`. Without it the box says
the guide can't answer.

**To ship:** not settled. `llama-server` from llama.cpp (MIT) is a separate program the game starts and stops, speaks
the same form, and should run this model (not tried): 28 MB for the Windows build on the processor, and there is an
Android one.

[NobodyWho](https://github.com/nobodywho-ooo/nobodywho) was the first idea for a writing model: a Godot plugin that
covers language, Whisper and speech. Not chosen for this half:

- the download is 367 MB, and nothing says it works with Godot 4.8;
- it runs inside the game, so a crash in the model takes the exhibit with it;
- the prebuilt download includes espeak-ng (GPL-3.0) for Kokoro, which would put GPL terms on what we
  distribute. Its own licence, EUPL-1.2, is no problem.

It stays a candidate for speech. Kokoro runs without espeak-ng (see Voice, below), either through a build of the
plugin that takes ready-made pronunciations or through a small runtime of its own.

## Voice

**In, built:** hold V and speak. whisper.cpp's server (MIT, `tools/fetch_runtime.sh`, on the processor) with `base.en`,
started and stopped by the game. What it heard shows as "You: ..." and is asked as if typed. No always-on listening.
It is given the part names as a hint. About 0.8 s a question on a synthetic voice *(your voice and microphone not
tried)*.

**In a browser:** no Whisper or sentence model, so voice input is hidden and typed questions match by words.
**Follow-up (wanted):** speech in the web build, for example whisper.cpp compiled to WebAssembly.

**Out, built:** the question and then the answer light up word by word, at the recording's pace where there is one,
else at 15 characters a second in silence.

**Out, recordings:** Kokoro 82M, your pick by ear ([what was compared, and how it runs here](../research/text-to-speech.md)),
voice Heart, reads six tokamak
answers ahead of time (`tools/voice/render.sh`), kept as `addons/immersive_instruction/voice/<id>.ogg` with a time for
each word. Speaking any answer while the game runs is not built.

**Pointing:** "this" and "that" mean the part under the mouse, or under the middle of the view on foot. That part, and
the part an answer is about, glow while they are talked about. A controller only needs another ray
(`MachinePointer.part_along`).

**At start:** the top left lists what works: answering (Ollama), speech to text, microphone, recorded voice. It goes
away when all do.

- **Target:** first sound within 1.5 s of letting go of the key *(assumed)*.
- **Words it cannot know:** tokamak, ITER, divertor and the like get a hand-written pronunciation. Kokoro's own
  dictionary covers the rest: all 1,013 words of today's tokamak entries, with only two more added by hand.
  So espeak-ng, the GPL part, is not needed.

## Milestones

| | What | Needs |
|---|---|---|
| `knowledge-base` | Done: 53 entries with sources, search, the test questions | nothing |
| `ask-typed` | Done: the question box, the three answers and the gap log, with the sentence matcher in your Ollama | nothing |
| `ask-spoken` | Done: hold V, Whisper | `ask-typed` |
| `answer-spoken` | Six recorded answers, the rest shown word by word. Left: speaking any answer | Kokoro running beside the game |
| `show-me` | The part talked about glows. Left: pulling it out | `ask-typed`, `take-apart` |

## Open questions

1. **What runs the matcher where there is no Ollama?** Answered for now: Ollama, started before the game.
   `llama-server` (28 MB) stays the candidate for later.
2. **Which of Kokoro's voices?** Five are recorded reading our own lines. Default: Heart, which its maker
   grades best.
3. **When it does not know, may a later writing model answer from its own memory, marked as unchecked?** Default: no,
   as you asked: admit it and log it.
