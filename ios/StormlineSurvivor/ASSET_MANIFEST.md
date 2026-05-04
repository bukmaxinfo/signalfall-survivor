# Signalfall Survivor Asset Manifest

This project now includes an original first-pass asset set for the native iOS game. The files are generated locally by `Tools/generate_assets.py` with Python standard-library drawing and synthesis code, so the art and audio can be rebuilt without external services.

## Art

- `AppIcon.appiconset`: opaque RGB iPhone, iPad, and App Store marketing icons.
- `Backdrop.imageset`: storm field backdrop for the playable scene.
- `Commander.imageset`: Relay Warden player sprite.
- `Walker.imageset`: baseline Static enemy sprite.
- `Skitter.imageset`: fast Static enemy sprite.
- `Brute.imageset`: armored Static enemy sprite.
- `Bulwark.imageset`: shielded Static siege enemy sprite.
- `Wisp.imageset`: unstable frost/beam-counter enemy sprite.
- `Boss.imageset`: Signal Doge boss sprite with Shiba-like face, antenna, collar core, and static arcs.
- `RelayTower.imageset`: Relay Seven tower sprite for the base and opening briefing.
- `SignalCore.imageset`: collectible XP pickup sprite.
- `IconRapidCore.imageset`, `IconHardSlugs.imageset`, `IconSplitBarrel.imageset`, `IconRailTips.imageset`, `IconCryoRounds.imageset`, `IconSentryDrone.imageset`, `IconArcMortar.imageset`, `IconChainSpark.imageset`, `IconPhaseBeam.imageset`, and `IconPlateWall.imageset`: module art for level-up cards.
- `IconOperatorPulse.imageset`: active ability art for the Operator Pulse HUD button.
- `HubShop.imageset`, `HubWarden.imageset`, `HubCore.imageset`, `HubBattle.imageset`, `HubBase.imageset`, `HubLegion.imageset`, and `HubField.imageset`: command hub navigation and panel icon art.

## Audio

- `ambient_static.wav`: looping storm ambience.
- `deploy.wav`: run start cue.
- `shoot.wav`: core rifle shot.
- `enemy_hit.wav`: enemy hit response.
- `enemy_down.wav`: enemy defeat response.
- `core_pickup.wav`: signal core collection cue.
- `level_up.wav`: upgrade panel cue.
- `breach.wav`: base breach impact.
- `boss_warning.wav`: boss lane telegraph alarm.
- `boss_spawn.wav`: boss arrival stinger.
- `boss_down.wav`: boss defeat stinger.
- `victory.wav`: successful broadcast cue.

## Regenerating

Run this from the repository root:

```sh
python3 ios/StormlineSurvivor/Tools/generate_assets.py
```

The generated art is written to `StormlineSurvivor/Assets.xcassets`, and the generated audio is written to `StormlineSurvivor/Audio`. The Xcode target includes the asset catalog and every WAV file in the app resources.
