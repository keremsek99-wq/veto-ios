# VETO — architecture

## The game

- **Daily VETO #N.** Five cards per calendar day (#1 = 01.12.2026, the user's own day).
  Four flawed, one clean. Free forever; it is the habit and the share loop.
- **A card** is 3–6 short lines of AI-made work in one of six tracks (finance, code, marketing,
  operations, contracts, everyday). A flawed card has exactly one planted flaw at `flawLine`.
- **Eight flaw types:** phantom source, unit slip, silent overreach, off-by-one, yes-man,
  number drift, scope creep, confident gap.
- **A turn:** tap the suspect line → set confidence 50–100% → swipe left (VETO, needs a line) or
  right (TRUST). Stamp, then reveal: the flaw line, a one-line verdict, an explanation, points.

## Scoring (`Veto/Model/Scoring.swift`)

`c = (confidence − 50) / 50`

| Outcome | When | Points |
| --- | --- | --- |
| caught | VETO on a flawed card, right line | 10 + 10c |
| wrong line | VETO on a flawed card, wrong line | 3 |
| missed | TRUST on a flawed card | −(6 + 16c) |
| cleared | TRUST on a clean card | 6 + 8c |
| false alarm | VETO on a clean card | −(4 + 12c) |

Score starts at 600, clamped to 0–1000. Tiers: Trusting < 500 ≤ Wary < 700 ≤ Sharp < 850 ≤ Unfoolable.
Confident misses cost more than confident catches earn, so the bet only pays if it's honest.
Calibration compares the most-used confidence level with the hit rate at that level (≥ 5 cards).

## Content

1. **Bundled pool** (`Veto/Resources/drills.json`, from `pipeline/seed_drills.py`): 48 hand-checked
   cards, 37 flawed and 11 clean. Always available offline.
2. **Daily selector** (`DailySelector.swift`, mirrored in `pipeline/selector.py`): SplitMix64 +
   Fisher–Yates with fixed seeds, so every device picks the same five for a day from the pool.
   Flawed cards walk a fixed permutation (no repeats for 9 days with 37 flawed cards).
   Parity is pinned in `DailySelectorTests` and `checks.yml`.
3. **Daily packs** (`docs/packs/YYYY-MM-DD.json`): `content.yml` runs at 03:17 UTC and calls
   `pipeline/generate_pack.py` for the next two days. Each card is generated with a planted flaw of a
   given type (or none), then a separate blind call must find the same line (or say clean). Cards that
   fail are regenerated; a day that can't be filled is skipped. `content_rules.py` validates every pack.
   The app fetches its date's pack (8 s timeout) and only swaps it in before the first answer of the day.
   No pack → bundled pool.

## App

- `AppModel` (single `ObservableObject`): progress JSON in Application Support, day/streak/stats,
  practice selection (weakest flaw types first), remote pack refresh.
- `ProEntitlement`: StoreKit 2, `veto.pro.yearly` ($59.99, 2-week free trial; App Store Connect offers no 3-week option) and `veto.pro.monthly` ($9.99).
- Views: onboarding (welcome → how it works → tracks → paywall), Today, drill session (swipe card,
  stamp, reveal), day result with a light share card (`ImageRenderer` + `ShareLink`, squares only),
  Practice (Pro), Score (free: score, tier, streak, weakest spot; Pro: all blind spots, calibration,
  14-day history), You (tracks, subscription, reset).

## Free vs Pro

| | Free | Pro |
| --- | --- | --- |
| Daily VETO (5 cards) | ✓ | ✓ |
| Share card, streak, score, tier | ✓ | ✓ |
| Weakest blind spot | ✓ | ✓ |
| Practice rounds (by weakness, track, flaw type) | | ✓ |
| All blind spots, calibration, history | | ✓ |

## Open questions

- Pool size: 37 flawed cards cycle in ~9 days without packs. Turn on `ANTHROPIC_API_KEY` before launch
  or grow the seed pool.
- Practice draws from the bundled pool only; packs could be cached on device to widen it.
- Leaderboards / friend comparisons need a backend; deliberately out of v1.
