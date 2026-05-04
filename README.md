# Signalfall Survivor

An original survivor-style base-defense shooter about defending the last clean broadcast from a living electromagnetic storm called the Static.

The main project is a native iOS app in `ios/StormlineSurvivor`.

## Native iOS version

Open `ios/StormlineSurvivor/StormlineSurvivor.xcodeproj` in Xcode, select the `StormlineSurvivor` scheme, choose an iPhone simulator, and press Run.

The iOS project uses SwiftUI + SpriteKit and includes a unit-test target.

Story foundation: `ios/StormlineSurvivor/STORY.md`.
Production design notes: `ios/StormlineSurvivor/DESIGN_REFERENCE.md`.
Art/audio manifest: `ios/StormlineSurvivor/ASSET_MANIFEST.md`.

The native game now bundles an original generated asset pass: app icons, scene backdrop, player/enemy/relay/core sprites, looping ambience, and gameplay sound effects. It also has a command hub shell with profile/resources, bottom navigation, battle, shop, warden, core, base, legion, and field panels.

## Native gameplay

- Command hub shell with top resources, persistent bottom tabs, notification badges, and component panels for the full ready-game structure.
- Fixed Relay Seven defense instead of free arena movement.
- Tap/drag lanes to focus the relay cannon.
- Chapter-based waves with named bosses and enemy counter rules.
- First boss is now the Signal Doge/Doge of 404 with custom generated boss art.
- Signal cores now auto-collect into the warden, with a HUD progress bar showing XP to the next level.
- Lane threat warning strips call out breaches before the wall takes damage.
- Counter feedback labels show when attacks are resisted or correctly matched.
- Softer first-chapter balance gives new players more room to learn before the pressure ramps.
- Briefing intel and a HUD boss meter make stage threats readable.
- Boss breach lane telegraphs and chapter-specific boss tells make boss arrivals readable.
- Boss warning, arrival, and defeat stingers give major encounters their own audio identity.
- Operator Pulse gives the player an active emergency button during a run.
- Relay Failsafe gives one automatic comeback burst when the wall hits critical health.
- Level-up module cards now use original generated icon art for faster readability.
- Signal core pickups, level-up modules, and synthesized weapons.
- Persistent scrap upgrades for the wall, operator, and chip slots.
- Post-run reward summary points to the next affordable or needed meta upgrade.
- Generated Bulwark and Wisp art for armored and unstable enemy rules.

## Browser prototype

The earlier browser prototype is still here as a quick gameplay sketch. Open `index.html` directly in a browser, or serve the folder:

```sh
python3 -m http.server 4173
```

Then visit `http://localhost:4173`.

## Controls

- iOS: tap Deploy, then tap/drag lanes to focus fire.
- In-game buttons pause or restart the run.
- In-run tester speed button cycles `1x`, `2x`, `4x`, `8x`, and `16x`.
- The browser prototype keeps its older keyboard controls.

## Current prototype scope

- Native iOS is the main project; browser is only an older sketch.
- Command hub covering battle, shop, warden loadout, signal core, relay base, legion, and expedition/field systems.
- Chapter briefing and persistent meta upgrade screen
- Relay/base health and breach damage
- Walker, skitter, brute, bulwark, wisp, and boss enemy types
- Upgrade cards for fire rate, damage, split fire, piercing, cryo rounds, drones, mortar blasts, chain spark, phase beam, and wall armor
- Synthesis modules: Storm Lance, Glacial Array, Drone Hive, Bastion Circuit, and Dawn Prism
