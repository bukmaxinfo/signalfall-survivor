# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project layout

This repo holds two implementations of *Signalfall Survivor*, a fixed-relay base-defense survivor game:

- **`ios/StormlineSurvivor/`** — the primary, actively developed native iOS app (SwiftUI + SpriteKit).
- **`index.html` + `src/`** — an older browser prototype kept as a gameplay sketch. Do not port iOS changes here unless explicitly asked.

## Build, run, test (iOS — primary target)

The user typically opens Xcode directly: open `ios/StormlineSurvivor/StormlineSurvivor.xcodeproj`, pick the `StormlineSurvivor` scheme and an iPhone simulator, Run.

Headless builds and tests from the command line need `DEVELOPER_DIR` set to a real Xcode (the system default may point at Command Line Tools):

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
xcodebuild -project ios/StormlineSurvivor/StormlineSurvivor.xcodeproj \
  -scheme StormlineSurvivor \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  build

DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
xcodebuild -project ios/StormlineSurvivor/StormlineSurvivor.xcodeproj \
  -scheme StormlineSurvivor \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  test
```

Run a single test by appending `-only-testing:StormlineSurvivorTests/StormlineSurvivorTests/<methodName>` to the `test` invocation.

## Browser prototype

Open `index.html` directly, or `python3 -m http.server 4173` from the repo root.

## Asset pipeline

All art and audio are **procedurally generated** by `ios/StormlineSurvivor/Tools/generate_assets.py` using only the Python standard library. Re-run after changing the asset direction:

```sh
python3 ios/StormlineSurvivor/Tools/generate_assets.py
```

Output goes to `ios/StormlineSurvivor/StormlineSurvivor/Assets.xcassets/` (PNGs) and `…/Audio/` (WAVs). Both are committed to the repo and bundled into the Xcode target. If you add a new sprite/sound, you must (a) extend the generator, (b) re-run it, and (c) add the resulting imageset/file to the Xcode target.

When adding a new visual referenced from Swift (for example a new `EnemyKind` or `UpgradeKind`), the asset name must match the `textureName` / `iconTextureName` returned by the enum case in `GameTypes.swift`.

## Code architecture

The iOS game runs as a SpriteKit scene hosted inside a SwiftUI `SpriteView`. The entry point chain is small — most weight is in `GameScene.swift`.

```
StormlineSurvivorApp.swift  (@main, WindowGroup → ContentView)
ContentView.swift           (SpriteView wrapping a single GameScene)
GameScene.swift             (the entire runtime: state, sim, rendering, HUD, overlays)
GameTypes.swift             (data types: enums, structs, RelaySave persistence)
GameBalance.swift           (pure tuning constants and stateless math helpers)
```

Key things to know before editing:

- **`GameScene.swift` is one large file (~2750 lines) split into eight `private extension GameScene` blocks**, in this order: input/state guards → scene build → player/shooting/beam/mortar updates → spawn director → enemy damage/counters → real-time presentation (rain/particles/floaters/chains) → overlays and menus (opening, briefing, hub, upgrade, end screens) → run completion and meta-upgrade flow. When adding behavior, find the matching extension rather than starting a new section.
- **`update(_:)` runs the simulation in fixed substeps** (`maxSimulationStep = 1/30s`) so the in-run testing speed multiplier (1×–16×) stays stable. New per-frame logic that should be affected by the speed multiplier belongs in `updateSimulation(delta:)`; pure presentation (rain, particles, floaters, chains) runs at real time outside that loop, before the running/paused guard.
- **`didChangeSize(_:)` calls `resetGame()`**, so a rotation or split-view resize wipes the active run. Don't rely on persisting in-flight state across size changes; if you need to, route it through `RelaySave` first.
- **`GameBalance` is the single source of truth for tuning.** It is intentionally stateless and pure — every formula is a `static func` (spawn pressure, XP curve, base armor, scrap rewards, counter multipliers, failsafe thresholds, etc.). Tests in `StormlineSurvivorTests.swift` pin many of these formulas. When changing balance, update `GameBalance` and the corresponding test assertions together; do not inline magic numbers into `GameScene`.
- **Damage tags drive counters.** `DamageTag` (kinetic/frost/arc/explosive/drone/beam) on bullets/blasts is matched against `EnemyKind` traits via `GameBalance.damageMultiplier(for:tags:)` and `counterFeedback(for:tags:)`. New weapons must declare their tags so existing counter rules apply automatically.
- **Two state buckets, don't confuse them.** `PlayerStats` (in `GameTypes.swift`) is the run-scoped loadout — damage, fire rate, upgrade levels, unlocked synthesis — and is rebuilt every `resetGame()`. `RelaySave` is the persisted meta-progression (chapter unlock, scrap, wall/operator/chip tiers, best score). New in-run modifiers go on `PlayerStats`; new meta-upgrades go on `RelaySave`.
- **Persistence: `RelaySave` is the only persisted state**, stored in `UserDefaults` under key `signalfall.relaySave.v1`. `normalized()` clamps fields to current `GameBalance` caps on every load/write — so adding a new persisted field means extending `CodingKeys`, the custom `init(from:)` (with `decodeIfPresent` defaults for forward-compat), `encode(to:)`, and `normalized()`. Never break read-back of existing saves; bump the storage key only if a clean wipe is intended.
- **Hub shell is data-driven.** `HubTab` in `GameTypes.swift` declares the seven persistent bottom-nav tabs and their icons/copy/cards; the hub UI in `GameScene` is built from these enums. Add a new system by extending `HubTab` rather than hardcoding panels.
- **Stages are defined declaratively.** `GameBalance.chapters: [StageDefinition]` drives wave duration, boss timing, spawn scale, and the weighted enemy table. Adding a chapter means appending one entry and (usually) a new boss visual.

## Documentation in `ios/StormlineSurvivor/`

These are kept in sync with the implementation; consult them before larger design changes:

- `STORY.md` — narrative and naming foundation.
- `DESIGN_REFERENCE.md` — production backlog, current scope, open design questions.
- `ASSET_MANIFEST.md` — list of generated imagesets and audio files and what each is for.
