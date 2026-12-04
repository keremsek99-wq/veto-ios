"""Python mirror of Veto/Model/DailySelector.swift.

Used by the content workflow to know which bundled cards a day falls back to,
and by the Swift tests (pinned ids) to prove both sides pick the same five.
"""
from __future__ import annotations

import json
import sys
from datetime import date
from pathlib import Path

MASK = (1 << 64) - 1
EPOCH = date(2026, 12, 1)
CARDS_PER_DAY = 5
FLAWED_PER_DAY = 4


class SplitMix64:
    def __init__(self, seed: int) -> None:
        self.state = seed & MASK

    def next(self) -> int:
        self.state = (self.state + 0x9E3779B97F4A7C15) & MASK
        z = self.state
        z = ((z ^ (z >> 30)) * 0xBF58476D1CE4E5B9) & MASK
        z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) & MASK
        return z ^ (z >> 31)


def day_index(day: date) -> int:
    return (day - EPOCH).days + 1


def stable_shuffle(items: list, seed: int) -> list:
    array = list(items)
    rng = SplitMix64(seed)
    for i in range(len(array) - 1, 0, -1):
        j = rng.next() % (i + 1)
        array[i], array[j] = array[j], array[i]
    return array


def drills_for_day(pool: list[dict], index: int) -> list[dict]:
    flawed = sorted((d for d in pool if d.get("flawLine") is not None), key=lambda d: d["id"])
    clean = sorted((d for d in pool if d.get("flawLine") is None), key=lambda d: d["id"])
    if len(flawed) < FLAWED_PER_DAY or not clean:
        return pool[:CARDS_PER_DAY]
    flawed_order = stable_shuffle(flawed, 0x5645544F)
    clean_order = stable_shuffle(clean, 0x434C4541)
    d = max(index, 1) - 1
    picks = [flawed_order[(d * FLAWED_PER_DAY + k) % len(flawed_order)] for k in range(FLAWED_PER_DAY)]
    rng = SplitMix64((d * 7919 + 17) & MASK)
    slot = rng.next() % (len(picks) + 1)
    picks.insert(slot, clean_order[d % len(clean_order)])
    return picks


def load_pool(path: Path) -> list[dict]:
    return json.loads(path.read_text(encoding="utf-8"))["drills"]


if __name__ == "__main__":
    root = Path(__file__).resolve().parent.parent
    pool = load_pool(root / "Veto" / "Resources" / "drills.json")
    for n in (int(a) for a in (sys.argv[1:] or ["1", "2", "3", "38"])):
        print(n, [d["id"] for d in drills_for_day(pool, n)])
