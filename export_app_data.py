#!/usr/bin/env python3
"""Build the Flutter app's bundled data from the transcripts.

    python3 export_app_data.py

Writes:
    assets/data/surahs.json            updates each surah's duration to match your audio
    assets/data/transcripts/NNN.json   segments with word-level timings
    assets/data/search_index.json      every segment's text, for full-text search

Names, meanings, search aliases and ayah counts are kept as they are in surahs.json.
All 114 surahs must be transcribed first (python3 transcribe.py --all).
"""
import json
from pathlib import Path

from transcribe import OUT_DIR, PUNCT_FIX, SENTENCE_END, build_segments

ROOT = Path(__file__).resolve().parent
DATA = ROOT / "assets" / "data"

CORRECTIONS = OUT_DIR / "corrections.json"
_TRAIL = "".join(SENTENCE_END) + "،؛"


def _bare(t: str) -> str:
    # Same punctuation folding as clean(), so "قاف。" matches "قاف".
    return t.translate(PUNCT_FIX).strip().rstrip(_TRAIL)


def apply_corrections(words: list, fixes: list, nnn: str) -> list:
    """Rewrites runs of transcribed words with what the audio says.

    A run that becomes more (or fewer) words shares its time span between the
    new words by length, so the highlight still follows the voice.
    """
    for fix in fixes:
        find, repl = fix["find"].split(), fix["replace"].split()
        idx = [i for i, w in enumerate(words) if w.get("type") == "word"]
        hits = [k for k in range(len(idx) - len(find) + 1)
                if [_bare(words[idx[k + j]]["text"]) for j in range(len(find))] == find]
        if len(hits) != 1:
            raise SystemExit(f"{nnn}: correction {fix['find']!r} matched {len(hits)} times (needs exactly 1)")
        run = idx[hits[0]:hits[0] + len(find)]
        # Context words that stay the same keep their own timing.
        while len(find) > 1 and len(repl) > 1 and find[0] == repl[0]:
            find, repl, run = find[1:], repl[1:], run[1:]
        while len(find) > 1 and len(repl) > 1 and find[-1] == repl[-1]:
            find, repl, run = find[:-1], repl[:-1], run[:-1]
        first, last = words[run[0]], words[run[-1]]
        trail = last["text"].translate(PUNCT_FIX).strip()[len(_bare(last["text"])):]
        start, end = first["start"], last["end"]
        total = sum(len(r) for r in repl)
        new, t = [], start
        for j, r in enumerate(repl):
            if j:
                new.append({"text": " ", "start": t, "end": t, "type": "spacing"})
            e = end if j == len(repl) - 1 else round(t + (end - start) * len(r) / total, 3)
            new.append({"text": r + (trail if j == len(repl) - 1 else ""), "start": t, "end": e, "type": "word"})
            t = e
        words = words[:run[0]] + new + words[run[-1] + 1:]
    return words


def main() -> None:
    surahs = json.loads((DATA / "surahs.json").read_text(encoding="utf-8"))
    (DATA / "transcripts").mkdir(parents=True, exist_ok=True)
    index = []
    corrections = json.loads(CORRECTIONS.read_text(encoding="utf-8")) if CORRECTIONS.exists() else {}
    for surah in surahs:
        n = surah["n"]
        nnn = f"{n:03}"
        raw = json.loads((OUT_DIR / nnn / f"{nnn}_Transcribed.raw.json").read_text(encoding="utf-8"))
        words = apply_corrections(raw["words"], corrections.get(nnn, []), nnn)
        segs = build_segments(words, with_words=True)
        (DATA / "transcripts" / f"{nnn}.json").write_text(
            json.dumps({"n": n, "s": [[s["start"], s["end"], s["words"]] for s in segs]},
                       ensure_ascii=False, separators=(",", ":")),
            encoding="utf-8",
        )
        for i, s in enumerate(segs):
            index.append([n, i, s["start"], s["text"]])
        surah["dur"] = round(raw["audio_duration_secs"], 1)
    (DATA / "surahs.json").write_text(json.dumps(surahs, ensure_ascii=False, indent=1), encoding="utf-8")
    (DATA / "search_index.json").write_text(json.dumps(index, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"surahs: {len(surahs)}, segments: {len(index)}")


if __name__ == "__main__":
    main()
