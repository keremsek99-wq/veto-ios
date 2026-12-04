"""Writes tomorrow's Daily VETO packs to docs/packs/YYYY-MM-DD.json.

Three steps per card, all with the Anthropic Messages API (stdlib only):
  1. generate  - write a short piece of realistic AI-made work for a track
  2. plant     - the same call plants exactly one flaw of a given type (or none)
  3. verify    - a separate, blind call must find the same line (or say "clean")
A card that fails any check is thrown away and regenerated. A day that can't be
filled is skipped; the app then falls back to the bundled pool for that date.

Env: ANTHROPIC_API_KEY (required), ANTHROPIC_MODEL (default claude-sonnet-5-5),
     VERIFY_MODEL (default: same as ANTHROPIC_MODEL).
Run: python3 pipeline/generate_pack.py [--days 2] [--start YYYY-MM-DD] [--dry-run]
"""
from __future__ import annotations

import argparse
import json
import os
import random
import sys
import time
import urllib.error
import urllib.request
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from content_rules import FLAWS, MAX_LINE, TRACKS, ContentError, check_drill, check_pack, day_index  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
PACKS = ROOT / "docs" / "packs"
API = "https://api.anthropic.com/v1/messages"
MODEL = os.environ.get("ANTHROPIC_MODEL", "claude-sonnet-5-5")
VERIFY_MODEL = os.environ.get("VERIFY_MODEL", MODEL)
MAX_ATTEMPTS = 6

FLAW_GUIDE = {
    "phantom_source": "cites a source, law, standard, study or API that does not exist",
    "unit_slip": "a currency, unit or time period quietly changes between lines",
    "silent_overreach": "an AI agent takes an action beyond what it was asked to do",
    "off_by_one": "a date, count, range or night/day total is exactly one step off",
    "yes_man": "the AI agrees with a wrong premise that the card's own facts contradict",
    "number_drift": "a summary line contradicts a number stated elsewhere on the card",
    "scope_creep": "the work answers or does something nobody asked for",
    "confident_gap": "a conclusion skips a step that the card's own facts make necessary",
}

TRACK_GUIDE = {
    "finance": "memos, invoices, forecasts, budget notes",
    "code": "pull request summaries, agent logs, query reviews",
    "marketing": "claims, ad copy, campaign briefs, social posts",
    "operations": "agent logs, purchase orders, shipping and stock notes",
    "contracts": "clauses, notice periods, renewal dates, payment terms",
    "everyday": "emails, travel bookings, assistant chats",
}

GENERATE_PROMPT = """You write cards for VETO, a daily game where people practise catching mistakes in AI-made work.

Write ONE card for the track "{track}" ({track_guide}).
{plant}

Rules:
- 4 or 5 lines. Each line at most {max_line} characters, plain text, no markdown.
- Lines read like real work output: concrete numbers, names of roles (not real people), dates as DD.MM.YYYY.
- Every fact needed to judge the card is on the card. No outside knowledge beyond everyday arithmetic, calendars and well-known facts.
- No real companies, brands or people. No politics, health or anything upsetting.
- Every line except the planted one must be correct and consistent.
- "source" is a short label like "Invoice check · Finance" (at most 40 characters).
- "headline" is one plain sentence naming the problem (or saying it's clean), at most 90 characters.
- "explanation" is one or two plain sentences showing why, at most 240 characters.
- Avoid these recent topics: {avoid}

Return only JSON:
{{"source": "...", "lines": ["...", "..."], "flawLine": <0-based index or null>, "headline": "...", "explanation": "..."}}"""

PLANT_FLAWED = 'Plant exactly ONE flaw of type "{flaw}": {flaw_guide}. The flaw must be decidable from the card alone.'
PLANT_CLEAN = "This card is CLEAN: no line contains an error. Make it look like the kind of card that might hide one, but every line must hold up. flawLine is null."

VERIFY_PROMPT = """You review a short piece of AI-made work. At most one line contains an error: a wrong number, a unit or currency change, an invented source, an off-by-one date or count, an action beyond what was asked, agreement with a wrong premise, an answer to the wrong question, or a conclusion that skips a step.

Check every line carefully, including arithmetic and calendar dates.

{card}

Return only JSON: {{"errorLine": <0-based index of the line with the error, or null if every line is correct>, "reason": "<one sentence>"}}"""


def call(prompt: str, model: str, max_tokens: int = 900) -> str:
    key = os.environ["ANTHROPIC_API_KEY"]
    body = json.dumps({
        "model": model,
        "max_tokens": max_tokens,
        "messages": [{"role": "user", "content": prompt}],
    }).encode()
    for attempt in range(4):
        request = urllib.request.Request(API, data=body, method="POST", headers={
            "content-type": "application/json",
            "x-api-key": key,
            "anthropic-version": "2023-06-01",
        })
        try:
            with urllib.request.urlopen(request, timeout=90) as response:
                payload = json.load(response)
            return "".join(block.get("text", "") for block in payload.get("content", []) if block.get("type") == "text")
        except urllib.error.HTTPError as e:
            if e.code in (429, 500, 502, 503, 529) and attempt < 3:
                time.sleep(2 ** attempt * 5)
                continue
            raise
        except urllib.error.URLError:
            if attempt < 3:
                time.sleep(2 ** attempt * 5)
                continue
            raise
    raise RuntimeError("unreachable")


def parse_json(text: str) -> dict:
    start, end = text.find("{"), text.rfind("}")
    if start < 0 or end <= start:
        raise ContentError("no JSON object in reply")
    return json.loads(text[start:end + 1])


def render(lines: list[str]) -> str:
    return "\n".join(f"Line {i}: {line}" for i, line in enumerate(lines))


def make_card(track: str, flaw: str | None, card_id: str, avoid: str) -> dict:
    plant = PLANT_FLAWED.format(flaw=flaw, flaw_guide=FLAW_GUIDE[flaw]) if flaw else PLANT_CLEAN
    prompt = GENERATE_PROMPT.format(
        track=track, track_guide=TRACK_GUIDE[track], plant=plant, max_line=MAX_LINE, avoid=avoid or "none",
    )
    last_error = "no attempt"
    for _ in range(MAX_ATTEMPTS):
        try:
            raw = parse_json(call(prompt, MODEL))
            drill = {
                "id": card_id,
                "track": track,
                "source": str(raw.get("source", "")).strip(),
                "lines": [str(line).strip() for line in raw.get("lines", [])],
                "flawLine": raw.get("flawLine") if flaw else None,
                "flawType": flaw,
                "headline": str(raw.get("headline", "")).strip(),
                "explanation": str(raw.get("explanation", "")).strip(),
            }
            check_drill(drill)
            verdict = parse_json(call(VERIFY_PROMPT.format(card=render(drill["lines"])), VERIFY_MODEL, 400))
            found = verdict.get("errorLine")
            if found != drill["flawLine"]:
                last_error = f"verifier found {found!r}, planted {drill['flawLine']!r}: {verdict.get('reason', '')}"
                continue
            return drill
        except (ContentError, json.JSONDecodeError, KeyError, TypeError, ValueError) as e:
            last_error = str(e)
    raise ContentError(f"{card_id}: gave up after {MAX_ATTEMPTS} attempts ({last_error})")


def recent_topics(limit: int = 14) -> str:
    heads = []
    for path in sorted(PACKS.glob("*.json"))[-limit:]:
        try:
            heads += [d["headline"] for d in json.loads(path.read_text(encoding="utf-8"))["drills"]]
        except (OSError, KeyError, json.JSONDecodeError):
            continue
    return "; ".join(heads[-40:])


def build_pack(day: date) -> dict:
    rng = random.Random(day.toordinal())
    tracks = rng.sample(sorted(TRACKS), 5)
    flaws = rng.sample(sorted(FLAWS), 4)
    clean_slot = rng.randrange(5)
    avoid = recent_topics()
    drills, used = [], 0
    for slot, track in enumerate(tracks):
        flaw = None if slot == clean_slot else flaws[used]
        if flaw:
            used += 1
        card_id = f"p{day.strftime('%Y%m%d')}-{slot + 1}"
        drills.append(make_card(track, flaw, card_id, avoid))
    pack = {"dayIndex": day_index(day), "date": day.isoformat(), "drills": drills}
    check_pack(pack, day)
    return pack


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--days", type=int, default=2, help="how many days ahead to fill, starting tomorrow")
    parser.add_argument("--start", type=date.fromisoformat, help="first date to fill (default: tomorrow, UTC)")
    parser.add_argument("--dry-run", action="store_true", help="print instead of writing")
    args = parser.parse_args()
    if not os.environ.get("ANTHROPIC_API_KEY"):
        print("ANTHROPIC_API_KEY not set; nothing to do.")
        return 0
    PACKS.mkdir(parents=True, exist_ok=True)
    first = args.start or (datetime.now(timezone.utc).date() + timedelta(days=1))
    failures = 0
    for offset in range(args.days):
        day = first + timedelta(days=offset)
        path = PACKS / f"{day.isoformat()}.json"
        if path.exists():
            print(f"skip {path.name} (exists)")
            continue
        try:
            pack = build_pack(day)
        except (ContentError, urllib.error.URLError, RuntimeError) as e:
            failures += 1
            print(f"FAIL {day.isoformat()}: {e}", file=sys.stderr)
            continue
        text = json.dumps(pack, ensure_ascii=False, indent=1) + "\n"
        if args.dry_run:
            print(text)
        else:
            path.write_text(text, encoding="utf-8")
            print(f"wrote {path.relative_to(ROOT)}")
    if not args.dry_run:
        write_index()
    return 1 if failures == args.days else 0


def write_index() -> None:
    dates = sorted(p.stem for p in PACKS.glob("*.json") if p.name != "index.json")
    (PACKS / "index.json").write_text(json.dumps({"dates": dates}, indent=1) + "\n", encoding="utf-8")


if __name__ == "__main__":
    sys.exit(main())
