"""Shared rules for VETO content: the bundled pool and the daily packs.

Mirrors Drill.isValid / DailyPack.isValid in Veto/Model/Drill.swift, plus the
editorial limits the app's card layout depends on.
Run: python3 pipeline/content_rules.py   (validates drills.json and docs/packs/*.json)
"""
from __future__ import annotations

import json
import re
import sys
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TRACKS = {"finance", "code", "marketing", "operations", "contracts", "everyday"}
FLAWS = {
    "phantom_source", "unit_slip", "silent_overreach", "off_by_one",
    "yes_man", "number_drift", "scope_creep", "confident_gap",
}
MAX_LINE = 46
EPOCH = date(2026, 12, 1)
PACK_NAME = re.compile(r"^(\d{4})-(\d{2})-(\d{2})\.json$")


class ContentError(ValueError):
    pass


def check_drill(d: dict) -> None:
    where = d.get("id", "<no id>")
    for key in ("id", "track", "source", "lines", "headline", "explanation"):
        if not d.get(key):
            raise ContentError(f"{where}: missing {key}")
    if d["track"] not in TRACKS:
        raise ContentError(f"{where}: unknown track {d['track']!r}")
    lines = d["lines"]
    if not isinstance(lines, list) or not 3 <= len(lines) <= 6:
        raise ContentError(f"{where}: needs 3–6 lines")
    for line in lines:
        if not isinstance(line, str) or not line.strip():
            raise ContentError(f"{where}: empty line")
        if len(line) > MAX_LINE:
            raise ContentError(f"{where}: line over {MAX_LINE} chars: {line!r}")
    flaw_line, flaw_type = d.get("flawLine"), d.get("flawType")
    if flaw_line is None:
        if flaw_type is not None:
            raise ContentError(f"{where}: clean card with a flawType")
    else:
        if not isinstance(flaw_line, int) or not 0 <= flaw_line < len(lines):
            raise ContentError(f"{where}: flawLine out of range")
        if flaw_type not in FLAWS:
            raise ContentError(f"{where}: unknown flawType {flaw_type!r}")
    if len(d["source"]) > 40:
        raise ContentError(f"{where}: source too long")
    if len(d["headline"]) > 90:
        raise ContentError(f"{where}: headline too long")
    if len(d["explanation"]) > 260:
        raise ContentError(f"{where}: explanation too long")


def check_pool(drills: list[dict]) -> None:
    ids = set()
    for d in drills:
        check_drill(d)
        if d["id"] in ids:
            raise ContentError(f"duplicate id {d['id']}")
        ids.add(d["id"])


def day_index(day: date) -> int:
    return (day - EPOCH).days + 1


def check_pack(pack: dict, day: date | None = None) -> None:
    drills = pack.get("drills")
    if not isinstance(drills, list) or len(drills) != 5:
        raise ContentError("pack needs exactly 5 drills")
    check_pool(drills)
    flawed = sum(1 for d in drills if d.get("flawLine") is not None)
    if flawed != 4:
        raise ContentError(f"pack needs 4 flawed and 1 clean, has {flawed} flawed")
    types = [d["flawType"] for d in drills if d.get("flawType")]
    if len(set(types)) != len(types):
        raise ContentError("pack repeats a flaw type")
    if day is not None:
        if pack.get("date") != day.isoformat():
            raise ContentError(f"pack date {pack.get('date')} != {day.isoformat()}")
        if pack.get("dayIndex") != day_index(day):
            raise ContentError(f"pack dayIndex {pack.get('dayIndex')} != {day_index(day)}")


def main() -> int:
    pool_path = ROOT / "Veto" / "Resources" / "drills.json"
    pool = json.loads(pool_path.read_text(encoding="utf-8"))["drills"]
    check_pool(pool)
    print(f"ok  {pool_path.relative_to(ROOT)}  ({len(pool)} drills)")
    packs = sorted(p for p in (ROOT / "docs" / "packs").glob("*.json") if p.name != "index.json")
    for path in packs:
        m = PACK_NAME.match(path.name)
        if not m:
            raise ContentError(f"bad pack file name {path.name}")
        day = date(int(m[1]), int(m[2]), int(m[3]))
        check_pack(json.loads(path.read_text(encoding="utf-8")), day)
        print(f"ok  {path.relative_to(ROOT)}")
    index_path = ROOT / "docs" / "packs" / "index.json"
    if index_path.exists():
        listed = json.loads(index_path.read_text(encoding="utf-8")).get("dates", [])
        on_disk = [p.stem for p in packs]
        if sorted(listed) != on_disk:
            raise ContentError("docs/packs/index.json does not match the pack files")
        print(f"ok  {index_path.relative_to(ROOT)}  ({len(listed)} dates)")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except ContentError as e:
        print(f"content error: {e}", file=sys.stderr)
        sys.exit(1)
