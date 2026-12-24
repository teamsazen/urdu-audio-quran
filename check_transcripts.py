#!/usr/bin/env python3
"""Quality-check transcripts produced by transcribe.py.

Usage:
    python3 check_transcripts.py          # all surahs
    python3 check_transcripts.py 5 6      # specific surahs

Reports, per surah: missing files, non-Urdu characters, segments over the length
limit, overlapping subtitles, and any text
lost between the full transcript and the segments. Also lists surahs not yet done.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "transcripts"
MAX_SEG = 12.5
ODD = re.compile(r"[^؀-ۿݐ-ݿﭐ-﷿ﹰ-﻿‌‍\s0-9.,!?؟،۔:;\"'()\-«»…]+")


def check(n: str) -> list:
    d = OUT / n
    files = {e: d / f"{n}_Transcribed.{e}" for e in ("json", "srt", "txt", "raw.json")}
    missing = [e for e, p in files.items() if not p.exists() or p.stat().st_size == 0]
    if missing:
        return [f"missing {', '.join(missing)}"] if len(missing) < 4 else None
    data = json.loads(files["json"].read_text(encoding="utf-8"))
    segs, issues = data["segments"], []
    if not segs:
        issues.append("no segments (empty transcript)")
    for s in segs:
        for m in ODD.finditer(s["text"]):
            a = max(0, m.start() - 15)
            issues.append(f"odd chars {m.group()!r} in #{s['index']}: …{s['text'][a:m.end() + 15]}…")
        if s["end"] - s["start"] > MAX_SEG:
            issues.append(f"#{s['index']} is {s['end'] - s['start']:.0f}s long")
    for a, b in zip(segs, segs[1:]):
        if b["start"] < a["end"] - 0.01:
            issues.append(f"#{a['index']} and #{b['index']} overlap")
    joined = re.sub(r"\s+", "", "".join(s["text"] for s in segs))
    if joined != re.sub(r"\s+", "", data["full_text"]):
        issues.append("segments text differs from full_text")
    return issues


def main() -> None:
    nums = [f"{int(x):03}" for x in sys.argv[1:]] or [f"{i:03}" for i in range(1, 115)]
    pending, clean = [], 0
    for n in nums:
        issues = check(n)
        if issues is None:
            pending.append(n)
        elif issues:
            print(f"[{n}]")
            for i in issues:
                print(f"    {i}")
        else:
            clean += 1
    print(f"\n{clean} clean, {len(nums) - clean - len(pending)} with notes, {len(pending)} not transcribed")
    if pending:
        print("not transcribed:", " ".join(pending))


if __name__ == "__main__":
    main()
