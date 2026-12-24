#!/usr/bin/env python3
"""Transcribe Urdu Quran audio with ElevenLabs Speech-to-Text (word timestamps).

Usage:
    python3 transcribe.py 001            # one surah
    python3 transcribe.py 001 002 003    # several
    python3 transcribe.py --all          # 001..114 (skips ones already done)
    python3 transcribe.py 001 --force    # redo even if output exists

Outputs, per surah, in transcripts/<NNN>/:
    <NNN>_Transcribed.raw.json   full ElevenLabs response (word-level timings)
    <NNN>_Transcribed.json       clean segments: [{index, start, end, text}]
    <NNN>_Transcribed.srt        subtitles
    <NNN>_Transcribed.txt        readable transcript with [mm:ss] timestamps
"""
import argparse
import json
import os
import re
import sys
import time
from pathlib import Path

import requests

ROOT = Path(__file__).resolve().parent
AUDIO_DIR = ROOT / "audio"
OUT_DIR = ROOT / "transcripts"
API_URL = "https://api.elevenlabs.io/v1/speech-to-text"
MODELS = ["scribe_v2", "scribe_v1"]  # first one that the API accepts is used
SENTENCE_END = ("۔", ".", "!", "؟", "?")
# The model sometimes emits CJK / Devanagari / full-width punctuation; map it to Urdu.
PUNCT_FIX = str.maketrans({"。": "۔", "।": "۔", "॥": "۔", "！": "!", "？": "؟", "，": "،", "：": ":", "；": "؛"})


# Words the model wrote partly in Latin/Cyrillic/Gurmukhi script, with the Urdu meant.
WORD_FIX = {"چilla": "چلا", "جме": "جمے", "для": "لیے", "so": "تو", "سbil": "سبیل", "شفقਤ": "شفقت",
            "irshadat": "ارشادات", "سر直": "صریح", "ابrahim": "ابراہیم", "день": "دن", "민": "میم", "ہاں میم": "حا میم"}  # 046 opens with Ha-Mim
WORD_FIX_RE = re.compile("|".join(map(re.escape, sorted(WORD_FIX, key=len, reverse=True))))


def clean(text: str) -> str:
    text = text.translate(PUNCT_FIX)
    for _ in range(2):  # second pass lets one fix feed another (e.g. 민 -> میم -> حا میم)
        text = WORD_FIX_RE.sub(lambda m: WORD_FIX[m.group()], text)
    return text


def api_key() -> str:
    key = os.environ.get("ELEVENLABS_API_KEY")
    if not key:
        sys.exit("No API key: set ELEVENLABS_API_KEY")
    return key


def call_elevenlabs(audio: Path, key: str, attempt: int = 0) -> dict:
    last_error = None
    for model in MODELS:
        with audio.open("rb") as f:
            r = requests.post(
                API_URL,
                headers={"xi-api-key": key},
                data={
                    "model_id": model,
                    "language_code": "urd",
                    "timestamps_granularity": "word",
                    "tag_audio_events": "false",
                    "diarize": "false",
                },
                files={"file": (audio.name, f, "audio/mpeg")},
                timeout=600,
            )
        if r.status_code == 429 and attempt < 3:  # server busy: back off and retry
            print(f"    server busy, retrying in {30 * (attempt + 1)}s...", flush=True)
            time.sleep(30 * (attempt + 1))
            return call_elevenlabs(audio, key, attempt + 1)
        if r.ok:
            data = r.json()
            data["_model_id"] = model
            return data
        last_error = f"{model}: HTTP {r.status_code} {r.text[:300]}"
        if r.status_code not in (400, 404, 422):  # only fall back on bad-model errors
            break
    raise RuntimeError(last_error)


MAX_SEG_SECS = 12.0  # longer sentences get split at the most natural pause
MIN_SEG_SECS = 2.0   # never cut off a piece shorter than this


def split_long(group: list) -> list:
    """Recursively split a list of word tokens at its best pause until each piece is short."""
    words = [i for i, t in enumerate(group) if t["type"] == "word"]
    if len(words) < 2 or group[words[-1]]["end"] - group[words[0]]["start"] <= MAX_SEG_SECS:
        return [group]
    t0, t1 = group[words[0]]["start"], group[words[-1]]["end"]
    best, best_score = None, -1.0
    for a, b in zip(words, words[1:]):
        cut = group[a]["end"]
        if cut - t0 < MIN_SEG_SECS or t1 - cut < MIN_SEG_SECS:
            continue
        score = group[b]["start"] - cut  # silence between words
        if group[a]["text"].rstrip().endswith(("،", ",", "؛")):
            score += 0.5  # prefer commas
        if score > best_score:
            best, best_score = b, score
    if best is None:
        return [group]
    return split_long(group[:best]) + split_long(group[best:])


LONG_WORD_SECS = 3.0  # no single spoken word lasts this long; the extra is silence


def fix_swallowed_silence(group: list) -> None:
    """The model sometimes stretches one word across a long silence. Move the silence out.

    Last word of a sentence: trim its end. Any other word: the speech really comes at the
    end of the stretch, so pull the word (and the words before it in this sentence) forward.
    """
    words = [t for t in group if t["type"] == "word"]
    for k, w in enumerate(words):
        if w["end"] - w["start"] <= LONG_WORD_SECS:
            continue
        if k == len(words) - 1:
            w["end"] = w["start"] + 1.0
            continue
        delta = (w["end"] - 0.4) - w["start"]
        w["start"] += delta
        for t in group:
            if t is w:
                break
            t["start"] += delta
            t["end"] += delta


def build_segments(words: list, with_words: bool = False) -> list:
    """Group word tokens into sentence-level segments with start/end times.

    with_words=True also returns each segment's words as [text, start, end] (used by the app).
    """
    groups, buf = [], []
    for w in words:
        if w.get("type") == "audio_event":
            continue
        tok = {"type": w.get("type"), "start": w["start"], "end": w["end"], "text": clean(w["text"])}
        buf.append(tok)
        if tok["type"] == "word" and tok["text"].rstrip().endswith(SENTENCE_END):
            groups.append(buf)
            buf = []
    if buf:
        groups.append(buf)
    for g in groups:
        fix_swallowed_silence(g)
    segments = []
    for g in groups:
        for piece in split_long(g):
            ws = [t for t in piece if t["type"] == "word"]
            text = "".join(t["text"] for t in piece).strip()
            if ws and text:
                segments.append((ws[0]["start"], ws[-1]["end"], text, ws))
    out = []
    for i, (s, e, t, ws) in enumerate(segments, 1):
        seg = {"index": i, "start": round(s, 3), "end": round(e, 3), "text": clean(t)}
        if with_words:
            texts = [w["text"].strip() for w in ws]
            fixed = seg["text"].split()
            if len(fixed) == len(texts):  # carry multi-word fixes (e.g. حا میم) onto the words
                texts = fixed
            seg["words"] = [[x, round(w["start"], 2), round(w["end"], 2)] for x, w in zip(texts, ws)]
        out.append(seg)
    return out


def ts_srt(sec: float) -> str:
    ms = int(round(sec * 1000))
    h, ms = divmod(ms, 3_600_000)
    m, ms = divmod(ms, 60_000)
    s, ms = divmod(ms, 1000)
    return f"{h:02}:{m:02}:{s:02},{ms:03}"


def ts_short(sec: float) -> str:
    m, s = divmod(int(sec), 60)
    return f"{m:02}:{s:02}"


def write_outputs(surah: str, raw: dict, out: Path) -> list:
    segs = build_segments(raw.get("words", []))
    base = out / f"{surah}_Transcribed"
    meta = {
        "surah": surah,
        "source_audio": f"audio/{surah}.mp3",
        "language_code": raw.get("language_code"),
        "audio_duration_secs": raw.get("audio_duration_secs"),
        "model_id": raw.get("_model_id"),
        "transcription_id": raw.get("transcription_id"),
        "full_text": clean(raw.get("text", "").strip()),
        "segments": segs,
    }
    Path(f"{base}.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")
    Path(f"{base}.srt").write_text(
        "\n".join(f"{s['index']}\n{ts_srt(s['start'])} --> {ts_srt(s['end'])}\n{s['text']}\n" for s in segs),
        encoding="utf-8",
    )
    Path(f"{base}.txt").write_text(
        f"Surah {surah} — Urdu transcript\n\n"
        + "\n".join(f"[{ts_short(s['start'])} - {ts_short(s['end'])}] {s['text']}" for s in segs)
        + "\n",
        encoding="utf-8",
    )
    return segs


def process(surah: str, key: str, force: bool) -> None:
    audio = AUDIO_DIR / f"{surah}.mp3"
    if not audio.exists():
        print(f"[{surah}] missing {audio}")
        return
    out = OUT_DIR / surah
    out.mkdir(parents=True, exist_ok=True)
    raw_path = out / f"{surah}_Transcribed.raw.json"
    if raw_path.exists() and not force:
        print(f"[{surah}] already transcribed (use --force to redo)")
        return
    print(f"[{surah}] uploading to ElevenLabs...", flush=True)
    raw = call_elevenlabs(audio, key)
    if not raw.get("text", "").strip():  # API occasionally returns an empty transcript
        print(f"[{surah}] empty transcript returned, retrying once...", flush=True)
        raw = call_elevenlabs(audio, key)
        if not raw.get("text", "").strip():
            raise RuntimeError("ElevenLabs returned an empty transcript twice")
    raw_path.write_text(json.dumps(raw, ensure_ascii=False, indent=2), encoding="utf-8")
    segs = write_outputs(surah, raw, out)
    print(f"[{surah}] done: {len(segs)} segments, model {raw['_model_id']} -> {out.relative_to(ROOT)}/")


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("surahs", nargs="*", help="surah numbers, e.g. 1 or 001")
    p.add_argument("--all", action="store_true")
    p.add_argument("--force", action="store_true")
    p.add_argument("--rebuild", action="store_true",
                   help="regenerate json/srt/txt from saved raw responses (no API calls)")
    a = p.parse_args()
    nums = [f"{i:03}" for i in range(1, 115)] if a.all else [f"{int(n):03}" for n in a.surahs]
    if not nums:
        p.error("give surah numbers or --all")
    if a.rebuild:
        for n in nums:
            raw_path = OUT_DIR / n / f"{n}_Transcribed.raw.json"
            if raw_path.exists():
                segs = write_outputs(n, json.loads(raw_path.read_text(encoding="utf-8")), raw_path.parent)
                print(f"[{n}] rebuilt: {len(segs)} segments")
        return
    key = api_key()
    for n in nums:
        try:
            process(n, key, a.force)
        except Exception as e:  # keep going on batch runs
            print(f"[{n}] FAILED: {e}")


if __name__ == "__main__":
    main()
