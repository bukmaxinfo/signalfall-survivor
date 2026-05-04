# First Five Minutes Script

The spine of new-player retention. Every beat below is a design contract: if any beat misses, the funnel leaks.

## What the first session must deliver

1. **Loop legibility.** Within 60 seconds the player understands: drag → kill → collect → upgrade.
2. **One unambiguous "wow."** A rare gold core drop, a satisfying first level-up, or the boss telegraph. At least one of these has to land.
3. **A reachable win, or an obvious near-win.** Chapter 1 is balanced so a clean first run wins or ends with the boss visible.
4. **A reason to redeploy.** Post-run summary always names the *next* meta-upgrade with a price, so the second tap on the app has a goal.

## Beat-by-beat (target timing)

| Time | Beat | What the player sees | What we need to deliver |
|---|---|---|---|
| 0:00 | Launch | Splash → opening story overlay | One-tap skip. Story under 4 lines. |
| 0:10 | Battle hub | Chapter card, threat intel, Deploy CTA | Hub must default to `.battle`. Deploy reachable in ≤2 taps from cold launch. |
| 0:25 | Deploy | Backdrop fade-in, first Walker in ~0.7s | Generous first-spawn timing. Lane the player is already touching gets the spawn. |
| 0:40 | First kill | Walker dies, signal core flies to player, XP bar nudges | Auto-collect must visibly *travel*, not teleport. Floating "+N" green text. |
| 1:00 | First rare drop (probabilistic) | Gold core, larger, slow rotation, "+N GOLD" floater | 5% drop is calibrated so most first runs see at least one in the first 3 minutes. |
| 1:15 | First level-up | Three module cards | Cards readable on smallest iPhone. No more than 8 words per card. |
| 1:45 | Skitter introduction | Faster blue enemies | Single skitter the first time, not a pack. Player must have *time* to learn the speed. |
| 2:30 | First wall damage | Brute breaches a lane, shake, breach.wav | Wall must visibly drop, then stabilize. Not a death spiral. |
| 3:00 | Boss warning | Lane telegraph + boss_warning.wav | 12s lead time on Chapter 1. Telegraph must be visible without HUD obscuring it. |
| 3:45 | Boss arrival | Doge of 404 enters, boss meter appears | Boss meter pinned to top, doesn't move. |
| 4:30 | Boss defeated (skilled) or wipe | victory.wav or game-over panel | Both endings show scrap. Both name the next meta-upgrade. |
| 5:00 | Post-run | Summary panel with chapter unlock or retry CTA | "Ready: Wall 24" if the player can afford a meta-upgrade — that's the redeploy hook. |

## Failure modes to guard against

- **Empty first 30 seconds.** If the first Walker takes longer than 1.5s after Deploy, players think the game is broken.
- **Level-up card vocabulary.** "Phase Beam" and "Bastion Circuit" mean nothing on first read. Cards must use the **detail** string (`"Sweep Wisps and armor"`) at full size, with the title smaller.
- **Boss before second level-up.** If a Chapter-1 player is still at level 1 when the boss spawns, they will die. `bossAppearsAt: 118` is currently safe given `xpProgressFraction` curves; stay vigilant after balance tweaks.
- **Game-over with no scrap.** Even on a wipe, hand out at least 8 scrap. `scrapAward` floors at 8 today — keep it.
- **Tester speed button visible to players.** Now gated behind `#if DEBUG`. Don't undo this.

## Tutorial gates we are NOT shipping

- No modal "tap to drag" tutorial. The drag-to-aim is discoverable in under 5 seconds; a modal is friction.
- No "press here" highlights on level-up cards.
- No story text mid-run.

The opening scene story overlay is the only narrative interruption. Everything else is communicated through HUD and combat feedback (counter labels, lane warnings, boss telegraphs).

## How to validate this script

A new build is "first-5-minutes correct" if a tester who has never seen the game:
1. Reaches Deploy without help in under 30 seconds.
2. Survives to the boss telegraph without help.
3. Can name the core loop after the run ("you aim, you kill, you upgrade").
4. *Wants* to play a second run. (Ask: "would you tap Deploy again?")

Three out of four passes. All four is the target. Anything below three means a beat above is missing.
