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
question -> word search -> model: which numbered   -> model: answer from   -> rule check -> answer + its entry
            (5 entries)    sentence says it, or 0      that entry alone,        |
               |                       |               and does it tell?        |
               +--- nothing known -----+--- 0 ---------------+--- no -----------+--> "I don't know that one"
                                                                                     + a line in the gap log
```

**Knowledge base.** One markdown file per entry in `addons/immersive_instruction/knowledge/<exhibit>/`:
frontmatter with `id` (the part id where there is one), `title`, `asks` (questions it answers, in plain
words), `sources` (links); then one to three short paragraphs. The panel you see on clicking a part shows
the same entry, so there is one text to keep right. 53 entries: the parts, the four designs and their
differences, fusion, fission, the power plant and the energy comparisons.

**Finding entries.** Word search over title, `asks` and body, in GDScript, with no model at all
(`ask/knowledge_search.gd`). On questions it had not met, a right entry was among the first five for 26 of 27
and 24 of 27. After adding the missing `asks` it is for all 96 answerable questions, and the tests hold it to
that. That is enough while a writing model picks among the five. With no writing model the order matters, and a
sentence matcher orders them better (see "Which small model").

**The gap decision is made mostly outside the model.** Small models would rather invent than decline, so:
1. too few of the question's words are in any entry: a gap, and the model is never called;
2. the model gets the five entries as numbered sentences, and names what is wanted and the sentence that says
   it, or 0 for none;
3. asked again with only that sentence's entry, it writes the answer, then says whether the answer tells what
   was asked;
4. a number or a name that is not in that entry is a gap (`ask/answer_check.gd`).

A JSON schema holds the model to that form both times. A model that is not running is not a gap: the box says
so and nothing is logged.

**"What does this do?"** The design and part on show are passed on only when the question points at them (it,
this, here). Named every time, they pulled other questions towards them.

**Gap log.** `user://knowledge_gaps.jsonl`: the question, the time, the design and selected part, the nearest
entries and why it was refused. **Patching from outside** is a session like this one reading the log, writing
the missing entries with sources, and adding each question to the tests.

**Test sets.** `tests/ask/questions.json`: 60 questions, 40 answerable and 20 not (half close misses such as
"how much did ITER's cryostat cost?"). Pass: no invented answers on the 20, at least 36 of the 40. The smallest
model that passes wins.

Two more sets were written without seeing the entries. Each was scored once before anything was changed for it,
then used to patch the entries, so only its first score is a fair one:
`questions_fresh.json` (41: 29 answerable, 12 not, after moving one that an entry did answer) and
`questions_third.json` (45: 27 answerable, 18 not). The next model needs a fourth.
Run: `godot.sh --headless res://tools/ask/ask_eval.tscn -- model=... url=... questions=... jobs=1`.

## Results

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

## Which small model

**On hold.** You doubt that typed questions need a model of this size. So another session measured doing it with no
writing model: a small sentence matcher picks an entry, and the entry is shown as it was written.

The matcher is all-MiniLM-L6-v2 (46 MB, Apache 2.0), on the processor, about 12 ms a question. An entry's rank is the
average of its best match among its `asks` and title and its best match among its sentences, plus 0.02 times its word
search score (BM25). How sure it is comes from the best single match. Each set was run on the entries as they stood
before its patches:

| Set | Right entry first | In the first three |
|---|---|---|
| `questions.json` | 36 of 40 | 40 of 40 |
| `questions_fresh.json` | 25 of 29 | 28 of 29 |
| `questions_third.json` | 23 of 27 | 26 of 27 |

With cut-offs set on the first two sets, on the third:

| Best match | What the box shows | 27 answerable | 18 gaps |
|---|---|---|---|
| 0.79 and over | the entry | 6, all right | 0 |
| 0.61 to 0.79 | "the closest I have", plus two more | 13 right first, 2 right among the three, 1 wrong | 3 |
| under 0.61 | "I don't know that one", and the gap log | 5 wrongly | 15 |

Beside `qwen2.5:7b` on the same set: the right entry is on show for 21 of 27, against 18 right answers; 3 of 18 gaps
get a "closest" entry, against none. The two are not quite the same measure, since an entry on show still has to be
read to find the answer. A few variants were looked at on the third set, so a clean score needs a fourth.

Two extra checks for the gaps, a duplicate-question model and a reading model (82 MB each), gained too little and
were deleted.

If you would rather the guide worded its own answers, these are next, all Apache 2.0, sizes from Hugging Face on 2026-12-25. The one writing model
tried under 100 MB failed (SmolLM2-135M, above).

| Candidate | Q4_K_M | Why |
|---|---|---|
| Qwen3.5-2B | 1.28 GB | First to try: small enough for the processor, leaving the graphics card to the picture |
| Qwen3.5-0.8B | 0.53 GB | Only if 2B passes with room to spare |
| Gemma 4 E2B | 3.11 GB | Only if 2B fails; another maker, more than twice the size |
| `qwen2.5:7b` | 4.7 GB | Already in your Ollama. Passes only on questions it was tuned on, and takes 6.6 GB of the graphics card's 10 |

Ruled out unseen: Gemma 3 270M and 1B (not an open licence), LFM2.5 (its own licence), StartLux
(non-commercial).

## What runs it

**Now:** any server that speaks the OpenAI form at `http://127.0.0.1:11434`, so the Ollama already on this
machine. Without it the box says the guide can't answer.

**To ship:** `llama-server` from llama.cpp (MIT), a separate program the game starts and stops. The Windows
build for the processor is 28 MB, for the graphics card 31 MB, and there is an Android one. It speaks the same
form, so only the address changes. Built once a model is chosen.

[NobodyWho](https://github.com/nobodywho-ooo/nobodywho) was the first idea: a Godot plugin that covers language,
Whisper and speech. Not chosen for this half:

- the download is 367 MB, and nothing says it works with Godot 4.8;
- it runs inside the game, so a crash in the model takes the exhibit with it;
- the prebuilt download includes espeak-ng (GPL-3.0) for Kokoro, which would put GPL terms on what we
  distribute. Its own licence, EUPL-1.2, is no problem.

It stays a candidate for speech. Kokoro runs without espeak-ng (see Voice, below), either through a build of the
plugin that takes ready-made pronunciations or through a small runtime of its own.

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
| `knowledge-base` | Done: 53 entries with sources, search, the test questions | nothing |
| `ask-typed` | The question box, the gap rules and the gap log work, with `qwen2.5:7b`. Left: what answers without your Ollama | question 1 below |
| `ask-spoken` | Whisper in | `ask-typed` |
| `answer-spoken` | Kokoro reads the answer out | `ask-typed`; your pick among its voices |
| `show-me` | The answer pulls out and lights the part it is about | `ask-typed`, `take-apart` |

## Open questions

1. **Is the entry as written a good enough answer, or should the guide word its own?** Default: as written, with
   the 46 MB matcher. It cannot invent and leaves the graphics card alone, but it gives the whole entry, not a
   reply to the exact question, and often says "the closest I have". Wording its own needs a model of about
   1.3 GB (Qwen3.5-2B, with 28 MB of llama.cpp), not yet tried, and nothing that size is downloaded without your
   yes. The question box is not switched over until you choose.
2. **Which of Kokoro's voices?** Five are recorded reading our own lines. Default: Heart, which its maker
   grades best.
3. **When it does not know, may it answer from the model's own memory, marked as unchecked?** Default: no,
   as you asked: admit it and log it.
