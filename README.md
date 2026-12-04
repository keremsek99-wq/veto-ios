# VETO

**Hard to fool.** Five cards a day of AI-made work — emails, sheets, code diffs, contracts, agent logs.
Most hide one planted flaw; some are clean. Swipe left to VETO, right to TRUST, tap the line,
bet how sure you are. The Veto Score (start 600, 0–1000) and blind spots show what slips past you.

| Path | What |
| --- | --- |
| `Veto/` | SwiftUI app (iOS 17). XcodeGen: `xcodegen generate` |
| `VetoTests/` | Scoring, selector parity, content and persistence tests |
| `pipeline/` | Seed pool (`seed_drills.py`), content rules, Python selector mirror, daily pack generator |
| `docs/` | GitHub Pages: landing, privacy, terms, daily packs (`docs/packs/YYYY-MM-DD.json`) |
| `docs/ARCHITECTURE.md` | Game rules, scoring, content pipeline, monetisation |

## Run

```
xcodegen generate && open Veto.xcodeproj
```

No backend, no accounts. Progress is a JSON file in Application Support.

Debug launch arguments: `-seedState empty|sample|sampleDone`,
`-screen onboarding|paywall|today|drill|reveal|result|score|practice|you`, `-proOverride YES`.

## Tests

```
python3 pipeline/seed_drills.py && python3 pipeline/content_rules.py
```

iOS unit tests run in CI (`.github/workflows/build.yml`), which also pushes simulator screenshots
to the `ci-screenshots` branch. Simulator launches can't load StoreKit products, so the paywall
screenshot shows its "plans couldn't load" state; real prices appear in TestFlight.

## Going live (manual steps)

1. **Pages** (done): Settings → Pages → Deploy from branch → `main` / `docs`. Privacy and terms then live at
   `https://keremsek99-wq.github.io/veto-ios/privacy.html` and `/terms.html`.
2. **App ID** (done): register `com.keremsekerci.veto` (Team Y2QMC43SDB) with In-App Purchase.
3. **App Store Connect** (done): app "VETO: Spot AI Mistakes" (Apple ID 6842904197), bundle id above,
   subscription group `VETO Pro` with
   - `veto.pro.yearly` — $59.99 / year, introductory offer: free, 2 weeks
   - `veto.pro.monthly` — $9.99 / month, no intro offer
4. **Store listing** (done): subtitle, Education/Productivity, 4+, description, keywords, support and
   marketing URLs, review notes, free with 174 regions (China mainland excluded: AIGC filing), privacy
   "Data Not Collected" (needs **Publish**), screenshots from `store/compose.py`. Still needed: App Review
   contact details.
5. **Secrets** (Settings → Secrets and variables → Actions): `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`
   for `testflight.yml`; optional `ANTHROPIC_API_KEY` for `content.yml` (daily packs).
6. Run **testflight** from the Actions tab, attach the build and both subscriptions to 1.0, add the
   subscription review screenshot (paywall from TestFlight), submit.

App privacy label: Data Not Collected.

## License

The source is public so the work can be followed; it is **not** open source.
© 2026 Kerem Sekerci. All rights reserved.
Fonts keep their own licenses: Unbounded, JetBrains Mono and Instrument Serif are under the
SIL Open Font License (`Veto/Resources/Fonts/OFL-*.txt`).
