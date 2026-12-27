"""Reads a few knowledge entries aloud with Kokoro, ahead of time.

Owns: which entries are recorded, how words are said, and the word timings. Run it through
tools/voice/render.sh, which dumps the entries' prose first.

Writes addons/immersive_instruction/voice/<id>.ogg and <id>.json: {"text": prose, "words":
[[start_s, end_s, from_char, to_char], ...]}, one item per displayed word.
"""
import bisect
import json
import os
import re
import sys
import types
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VOICE_DIR = ROOT / "addons" / "immersive_instruction" / "voice"
RECORDED = [
    "tokamak",
    "tokamak.magnets.poloidal",
    "tokamak.magnets.solenoid",
    "tokamak.magnets.toroidal",
    "tokamak.plasma",
    "tokamak.vessel",
]
REPO = "hexgrad/Kokoro-82M"
VOICE = "af_heart"
SAMPLE_RATE = 24000
PARAGRAPH_PAUSE_S = 0.3

# Kokoro's notation (misaki): A = day, I = eye, O = go. Without espeak-ng a word missing from its
# dictionary is silently not said, so the render fails on one until it is listed here.
PRONUNCIATIONS = {
    "ITER": "ˈitəɹ",
    "SPARC": "spˈɑɹk",
    "divertor": "dIvˈɜɹTəɹ",
    "megajoules": "mˈɛɡəʤˌulz",
    "tighter": "tˈITəɹ",
    "tokamak": "tˈOkəmˌæk",
}

SILENT = re.compile(r"[;:,.!?—…\"“”() ]*")


def word_times(text, chunks):
    """[[start_s, end_s, from_char, to_char], ...] for each displayed word of `text`.

    `chunks` is [(tokens, offset_s, length_s), ...] in reading order: Kokoro's tokens, timed from the start
    of their own audio, which begins `offset_s` into the recording.
    """
    spans = [match.span() for match in re.finditer(r"\S+", text)]
    starts = [start for start, _ in spans]
    times = [None] * len(spans)
    cursor = 0
    for tokens, offset_s, length_s in chunks:
        for token in tokens:
            at = text.index(token.text, cursor)
            cursor = at + len(token.text)
            if token.start_ts is None or token.end_ts is None or SILENT.fullmatch(token.phonemes or ""):
                continue
            word = bisect.bisect_right(starts, at) - 1
            start = offset_s + min(token.start_ts, length_s)
            end = offset_s + min(token.end_ts, length_s)
            old = times[word]
            times[word] = (min(start, old[0]), max(end, old[1])) if old else (start, end)
    words, last_end = [], 0.0
    for (start, end), time in zip(spans, times):
        if time is None:
            if any(character.isalnum() for character in text[start:end]):
                raise ValueError("no time for the word %r" % text[start:end])
            time = (last_end, last_end)
        last_end = time[1]
        words.append([round(time[0], 3), round(time[1], 3), start, end])
    return words


def load_pipeline():
    os.environ.setdefault("HF_HOME", r"F:\tensor-models")
    os.environ.setdefault("HF_HUB_OFFLINE", "1")
    import misaki

    # Kokoro imports espeak-ng's wrapper (GPL) even when it is not used; it is not installed.
    def no_espeak(*args, **kwargs):
        raise RuntimeError("espeak-ng is not used")

    stub = types.ModuleType("misaki.espeak")
    stub.EspeakFallback = stub.EspeakG2P = no_espeak
    sys.modules["misaki.espeak"] = misaki.espeak = stub
    from kokoro import KPipeline

    pipeline = KPipeline(lang_code="a", repo_id=REPO)
    pipeline.g2p.lexicon.golds.update(PRONUNCIATIONS)
    return pipeline


def render(pipeline, text):
    """The entry's samples and word timings."""
    import numpy

    unknown = []

    def record_unknown(token):
        unknown.append(token.text)
        return "", 1

    pipeline.g2p.fallback = record_unknown
    pieces, chunks, samples = [], [], 0
    for paragraph in text.split("\n\n"):
        if pieces:
            pieces.append(numpy.zeros(int(PARAGRAPH_PAUSE_S * SAMPLE_RATE), dtype=numpy.float32))
            samples += len(pieces[-1])
        for result in pipeline(paragraph, voice=VOICE, split_pattern=None):
            audio = result.audio.numpy()
            chunks.append((result.tokens, samples / SAMPLE_RATE, len(audio) / SAMPLE_RATE))
            pieces.append(audio)
            samples += len(audio)
    if unknown:
        sys.exit("No pronunciation for: %s. Add each to PRONUNCIATIONS." % ", ".join(sorted(set(unknown))))
    return numpy.concatenate(pieces), word_times(text, chunks)


def main():
    """render_voice.py <prose.json from dump_prose.gd> [entry id ...]"""
    proses = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    pipeline = load_pipeline()
    import soundfile

    VOICE_DIR.mkdir(parents=True, exist_ok=True)
    for entry_id in sys.argv[2:] or RECORDED:
        audio, words = render(pipeline, proses[entry_id])
        with soundfile.SoundFile(VOICE_DIR / (entry_id + ".ogg"), "w", SAMPLE_RATE, 1,
                                 format="OGG", subtype="VORBIS") as ogg:
            # libsndfile's Vorbis encoder overflows the stack, silently, on a whole clip in one write.
            for start in range(0, len(audio), SAMPLE_RATE):
                ogg.write(audio[start:start + SAMPLE_RATE])
        (VOICE_DIR / (entry_id + ".json")).write_text(
            json.dumps({"text": proses[entry_id], "words": words}, ensure_ascii=False) + "\n",
            encoding="utf-8", newline="\n")
        print("rendered %s (%.1f s)" % (entry_id, len(audio) / SAMPLE_RATE), flush=True)
    size = sum(path.stat().st_size for path in VOICE_DIR.iterdir() if path.suffix in (".ogg", ".json"))
    print("VOICE %.2f MB" % (size / 1e6))


if __name__ == "__main__":
    main()
