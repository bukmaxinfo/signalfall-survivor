# Signalfall Survivor Production Backlog

This is the working design spine for the BangBang-inspired pivot. It keeps the useful lessons from fixed-base roguelike shooters while keeping Signalfall original in story, names, art direction, and economy.

## Current Target

Signalfall Survivor is a vertical fixed-relay defense game. The player is not running around the arena; they are the Relay Warden holding a defensive wall while the Static sends lane-based enemies toward Relay Seven.

## Core Loop

1. Aim the relay cannon at the most urgent lane.
2. Destroy Static receivers before they breach the wall.
3. Trigger Operator Pulse when a lane is collapsing.
4. Collect signal cores from defeated enemies.
5. Choose one emergency module on level-up.
6. Combine module levels into synthesized weapons.
7. Clear the chapter boss and spend scrap on permanent upgrades.

## Implemented In This Pass

- Ready-game command hub shell: profile/resources top bar, persistent seven-tab bottom navigation, notification badges, and dedicated panels for Shop, Warden, Core, Battle, Base, Legion, and Field systems.
- Chapter definitions with different enemy tables, durations, bosses, and pressure curves.
- Chapter threat intel and boss rules so counters are taught before a run starts.
- Fixed-base aiming instead of free player movement.
- Lane-weighted wave spawning.
- Auto-collecting signal cores so XP rewards always flow back to the player.
- HUD XP progress bar showing distance to the next level-up choice.
- Tester speed control that cycles 1x, 2x, 4x, 8x, and 16x using small simulation substeps.
- Non-verbal lane threat warning strips show which lanes are close to breaching.
- Boss spawn and chapter clear conditions.
- In-run boss meter with countdown and boss health state.
- Boss breach lane telegraph plus chapter-specific visible tells for boss arrivals.
- Boss warning, spawn, and defeat stingers for readable encounter audio.
- Operator Pulse active ability that repairs the wall and fires a counter burst.
- Beginner-friendly Chapter 1 tuning: slower spawn pressure, smaller early packs, lower boss HP scaling, stronger starting wall, cheaper first meta upgrades, and faster first level-up.
- Relay Failsafe comeback moment: once per run, critical wall health triggers an emergency repair, slow field, and pulse cooldown relief.
- Enemy counter rules for armored Bulwarks and unstable Wisps.
- Counter feedback labels teach rules during combat: armored, cracked, locked, phased, stagger, resist, and counter.
- Damage tags: kinetic, frost, arc, explosive, drone, and beam.
- Skill synthesis: Storm Lance, Glacial Array, Drone Hive, Bastion Circuit, Dawn Prism.
- Persistent relay progression: wall tier, operator rank, chip slots, best score, unlocked chapter, scrap.
- Post-run reward summary now shows total scrap, chapter unlocks, and the next/ready meta upgrade.
- Meta upgrade buttons on the opening briefing screen.
- New generated Bulwark and Wisp art assets.
- Generated command hub icon art for the seven persistent navigation tabs.
- Signal Doge boss art and first boss identity.

## Ready Game Shell

Reference screenshots point to a full mobile survivor product shell, not only a combat scene. Signalfall now tracks the required component map in original terms:

- Top profile and economy bar: warden identity, level, scrap, best score, wall status, and future premium resources.
- Persistent bottom navigation: Shop, Warden, Core, Battle, Base, Legion, and Field.
- Battle stage select: chapter title, threat intel, boss identity, reward/status readout, meta upgrade buttons, and deploy CTA.
- Warden loadout: operator portrait, equipment forge, gems/chips, inventory, and build plans.
- Signal Core: active skill deck, talent cards, core form, loadout slots, and disabled/locked skills.
- Shop/resources: resource packs, crates, daily deals, recharge hooks, and long-tail reward economy.
- Relay Base: research, training, defense, expedition, dining/support, ranking, and social facilities.
- Legion/social: guild hall, donations, legion shop, challenges, missions, and contribution loops.
- Field/expedition: patrol map, daily ops, event nodes, reward chests, and long-run rewards.
- Notification layer: badges on tabs/cards for claimable rewards, new unlocks, and attention-needed systems.

## Next Improvement Questions

- After the softening pass, does Chapter 1 now produce a win or near-win on a clean first run?
- Does Relay Failsafe feel like a dramatic save without removing the need to use Operator Pulse well?
- Do lane threat strips make last-second targeting decisions more readable without cluttering the playfield?
- Does each synthesis feel different enough in the first 60 seconds after unlocking?
- Do the counter labels teach Bulwarks, Wisps, Skitters, and bosses clearly without clutter?
- Does the post-run reward summary make scrap spending obvious after both wins and failed runs?
- Does the opening screen stay legible on smaller iPhones?
- Do boss breach telegraphs give enough reaction time without making the boss feel harmless?

## Production Direction

- Add more chapter families instead of only making enemies stronger.
- Add deeper boss mechanics now that each boss has a readable arrival tell.
- Add operator portraits and variant active abilities.
- Replace generated placeholder audio with layered music stems.
- Replace shell cards with dedicated art-backed scenes for shop, warden, core, base, legion, and expedition.
