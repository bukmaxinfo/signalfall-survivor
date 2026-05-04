import CoreGraphics
import Foundation
import UIKit
import XCTest
@testable import StormlineSurvivor

final class StormlineSurvivorTests: XCTestCase {
    func testXPRequirementGrowth() {
        XCTAssertEqual(GameBalance.startingXPRequirement, 6)
        XCTAssertEqual(GameBalance.nextXPRequirement(after: 6), 11)
        XCTAssertGreaterThan(GameBalance.nextXPRequirement(after: 20), 20)
    }

    func testTestingSpeedOptionsIncludeFastForward() {
        XCTAssertEqual(GameBalance.testingSpeedMultipliers, [1, 2, 4, 8, 16])
        XCTAssertEqual(GameBalance.testingSpeedMultiplier(at: -1), 1)
        XCTAssertEqual(GameBalance.testingSpeedMultiplier(at: 0), 1)
        XCTAssertEqual(GameBalance.testingSpeedMultiplier(at: 4), 16)
        XCTAssertEqual(GameBalance.testingSpeedMultiplier(at: 99), 16)
    }

    func testXPProgressFractionClampsForHUD() {
        XCTAssertEqual(GameBalance.xpProgressFraction(currentXP: 0, nextRequirement: 6), 0)
        XCTAssertEqual(GameBalance.xpProgressFraction(currentXP: 3, nextRequirement: 6), 0.5)
        XCTAssertEqual(GameBalance.xpProgressFraction(currentXP: 8, nextRequirement: 6), 1)
        XCTAssertEqual(GameBalance.xpProgressFraction(currentXP: -2, nextRequirement: 6), 0)
        XCTAssertEqual(GameBalance.xpProgressFraction(currentXP: 2, nextRequirement: 0), 0)
    }

    func testAutoCollectPullIsAlwaysAvailable() {
        let farAcceleration = GameBalance.pickupAutoCollectAcceleration(distance: 900, magnet: 176)
        let closeAcceleration = GameBalance.pickupAutoCollectAcceleration(distance: 40, magnet: 176)

        XCTAssertGreaterThan(farAcceleration, 0)
        XCTAssertGreaterThan(closeAcceleration, 0)
        XCTAssertLessThanOrEqual(farAcceleration, 1600)
        XCTAssertLessThanOrEqual(closeAcceleration, 1600)
        XCTAssertGreaterThan(GameBalance.pickupCollectRadius, 0)
        XCTAssertGreaterThan(GameBalance.pickupAutoCollectMaxSpeed, 0)
    }

    func testBaseArmorHasDamageFloor() {
        XCTAssertEqual(GameBalance.reducedBaseDamage(rawDamage: 20, armor: 0), 20)
        XCTAssertEqual(GameBalance.reducedBaseDamage(rawDamage: 20, armor: 0.75), 9)
        XCTAssertEqual(GameBalance.reducedBaseDamage(rawDamage: 20, armor: 2), 9)
    }

    func testSurvivalTimeFormatting() {
        XCTAssertEqual(GameBalance.formatTime(0), "00:00")
        XCTAssertEqual(GameBalance.formatTime(65.9), "01:05")
        XCTAssertEqual(GameBalance.formatTime(360), "06:00")
        XCTAssertEqual(GameBalance.formatTime(.infinity), "00:00")
        XCTAssertEqual(GameBalance.formatTime(.nan), "00:00")
    }

    func testChapterDefinitionsProgressDifficulty() {
        XCTAssertEqual(GameBalance.chapters.count, 4)
        XCTAssertEqual(GameBalance.stage(for: 99).id, 4)
        XCTAssertGreaterThan(GameBalance.stage(for: 3).spawnScale, GameBalance.stage(for: 1).spawnScale)
        XCTAssertTrue(GameBalance.stage(for: 2).enemyTable.contains { $0.kind == .bulwark })
        XCTAssertTrue(GameBalance.stage(for: 3).enemyTable.contains { $0.kind == .wisp })
        XCTAssertLessThan(GameBalance.stage(for: 1).maxWaves, GameBalance.stage(for: 3).maxWaves)
        XCTAssertFalse(GameBalance.stage(for: 2).threatIntel.isEmpty)
        XCTAssertFalse(GameBalance.stage(for: 3).bossRule.isEmpty)
    }

    func testEndlessChapterIsLastAndNeverFinishesByTime() {
        let endless = GameBalance.stage(for: 4)
        XCTAssertTrue(endless.isEndless)
        XCTAssertFalse(GameBalance.stage(for: 1).isEndless)
        XCTAssertFalse(GameBalance.stage(for: 2).isEndless)
        XCTAssertFalse(GameBalance.stage(for: 3).isEndless)
        XCTAssertGreaterThan(endless.duration, 1_000_000)
        XCTAssertGreaterThan(GameBalance.endlessBossHPGrowth, 0)
    }

    func testEarlyBalanceCurveIsForgiving() {
        let chapterOne = GameBalance.stage(for: 1)
        let openingPressure = GameBalance.spawnPressure(elapsed: 0, stage: chapterOne)
        XCTAssertLessThan(openingPressure, 0.8)
        XCTAssertGreaterThan(GameBalance.spawnInterval(wave: 1, pressure: openingPressure), 1.4)
        XCTAssertEqual(GameBalance.baselinePackSize(chapter: 1, wave: 4), 1)
        XCTAssertEqual(GameBalance.baselinePackSize(chapter: 1, wave: 5), 2)
        XCTAssertLessThan(GameBalance.enemyDifficulty(elapsed: chapterOne.bossAppearsAt, wave: 4, chapter: 1), 1.75)
        XCTAssertGreaterThan(GameBalance.startingBaseHP(wallTier: 0), 120)
    }

    func testRelayFailsafeCreatesComebackWindow() {
        let maxHP = GameBalance.startingBaseHP(wallTier: 0)
        XCTAssertEqual(GameBalance.relayFailsafeThreshold(maxHP: maxHP), maxHP * 0.34)
        XCTAssertGreaterThan(GameBalance.relayFailsafeRepair(maxHP: maxHP, chapter: 1), 40)
        XCTAssertGreaterThan(GameBalance.relayFailsafeRadius(chapter: 2), GameBalance.relayFailsafeRadius(chapter: 1))
        XCTAssertGreaterThan(GameBalance.relayFailsafeDamage(chapter: 3), GameBalance.relayFailsafeDamage(chapter: 1))
        XCTAssertLessThanOrEqual(GameBalance.relayFailsafePulseCooldownCap(), 5)
    }

    func testLaneThreatWarningIntensity() {
        let distance = GameBalance.laneThreatWarningDistance(chapter: 1)
        XCTAssertEqual(GameBalance.laneThreatIntensity(distanceToWall: distance + 1, warningDistance: distance), 0)
        XCTAssertEqual(GameBalance.laneThreatIntensity(distanceToWall: distance / 2, warningDistance: distance), 0.5)
        XCTAssertEqual(GameBalance.laneThreatIntensity(distanceToWall: 0, warningDistance: distance), 1)
        XCTAssertEqual(GameBalance.laneThreatIntensity(distanceToWall: -20, warningDistance: distance), 1)
        XCTAssertGreaterThan(GameBalance.laneThreatWarningDistance(chapter: 3), distance)
    }

    func testBossWarningWindowCreatesReadableTell() {
        let chapterOneLeadTime = GameBalance.bossWarningLeadTime(chapter: 1)
        XCTAssertEqual(chapterOneLeadTime, 12)
        XCTAssertGreaterThan(GameBalance.bossWarningLeadTime(chapter: 1), GameBalance.bossWarningLeadTime(chapter: 3))
        XCTAssertGreaterThanOrEqual(GameBalance.bossWarningLeadTime(chapter: 99), 8)
        XCTAssertEqual(GameBalance.bossWarningUrgency(timer: chapterOneLeadTime + 1, chapter: 1), 0)
        XCTAssertEqual(GameBalance.bossWarningUrgency(timer: chapterOneLeadTime / 2, chapter: 1), 0.5)
        XCTAssertEqual(GameBalance.bossWarningUrgency(timer: 0, chapter: 1), 1)
    }

    func testEnemyCounterRules() {
        XCTAssertLessThan(GameBalance.damageMultiplier(for: .bulwark, tags: [.kinetic]), 1)
        XCTAssertGreaterThan(GameBalance.damageMultiplier(for: .bulwark, tags: [.arc]), 1)
        XCTAssertLessThan(GameBalance.damageMultiplier(for: .wisp, tags: [.explosive]), 1)
        XCTAssertGreaterThan(GameBalance.damageMultiplier(for: .wisp, tags: [.frost]), 1)
        XCTAssertEqual(GameBalance.counterFeedback(for: .bulwark, tags: [.kinetic]), CounterFeedback(text: "ARMORED", isPositive: false))
        XCTAssertEqual(GameBalance.counterFeedback(for: .bulwark, tags: [.arc]), CounterFeedback(text: "CRACKED", isPositive: true))
        XCTAssertEqual(GameBalance.counterFeedback(for: .wisp, tags: [.frost]), CounterFeedback(text: "LOCKED", isPositive: true))
        XCTAssertEqual(GameBalance.counterFeedback(for: .wisp, tags: [.explosive]), CounterFeedback(text: "PHASED", isPositive: false))
        XCTAssertEqual(GameBalance.counterFeedback(for: .boss, tags: [.frost, .arc]), CounterFeedback(text: "COUNTER", isPositive: true))
    }

    func testSynthesisUnlockRequirements() {
        let locked = SynthesisKind.unlocked(by: [
            .hardSlugs: 2,
            .railTips: 2
        ])
        XCTAssertFalse(locked.contains(.stormLance))

        let unlocked = SynthesisKind.unlocked(by: [
            .hardSlugs: 2,
            .railTips: 2,
            .chainSpark: 1
        ])
        XCTAssertTrue(unlocked.contains(.stormLance))
    }

    func testUpgradeIconsAreMapped() {
        let iconNames = UpgradeKind.allCases.map(\.iconTextureName)
        XCTAssertEqual(iconNames.count, UpgradeKind.allCases.count)
        XCTAssertEqual(Set(iconNames).count, UpgradeKind.allCases.count)
        XCTAssertTrue(iconNames.allSatisfy { $0.hasPrefix("Icon") })
    }

    func testAudioResourcesAreBundled() {
        let audioNames = [
            "ambient_static",
            "shoot",
            "enemy_hit",
            "enemy_down",
            "core_pickup",
            "level_up",
            "breach",
            "deploy",
            "victory",
            "boss_warning",
            "boss_spawn",
            "boss_down"
        ]

        for name in audioNames {
            XCTAssertNotNil(Bundle.main.url(forResource: name, withExtension: "wav"), "\(name).wav should be bundled")
        }
    }

    func testReadyGameHubTabsCoverCoreComponents() {
        let rawTabs = HubTab.allCases.map(\.rawValue)
        let iconNames = HubTab.allCases.map(\.iconTextureName)

        XCTAssertEqual(HubTab.allCases.count, 7)
        XCTAssertEqual(HubTab.battle.systemCards.count, 4)
        XCTAssertTrue(rawTabs.contains("shop"))
        XCTAssertTrue(rawTabs.contains("operatorDeck"))
        XCTAssertTrue(rawTabs.contains("core"))
        XCTAssertTrue(rawTabs.contains("base"))
        XCTAssertTrue(rawTabs.contains("legion"))
        XCTAssertTrue(rawTabs.contains("expedition"))
        XCTAssertTrue(HubTab.shop.hasNotificationBadge)
        XCTAssertFalse(HubTab.battle.hasNotificationBadge)
        XCTAssertTrue(HubTab.allCases.allSatisfy { !$0.title.isEmpty && !$0.detail.isEmpty && !$0.shortTitle.isEmpty })
        XCTAssertTrue(HubTab.allCases.allSatisfy { $0.systemCards.count == 4 })
        XCTAssertEqual(Set(iconNames).count, HubTab.allCases.count)
        XCTAssertTrue(iconNames.allSatisfy { $0.hasPrefix("Hub") })
        for name in iconNames {
            XCTAssertNotNil(UIImage(named: name), "\(name) should be bundled")
        }
    }

    func testRelaySaveNormalization() {
        let save = RelaySave(highestUnlockedChapter: 99, scrap: -4, wallTier: 99, operatorRank: 99, chipSlots: 99, bestScore: -1).normalized()
        XCTAssertEqual(save.highestUnlockedChapter, GameBalance.chapters.count)
        XCTAssertEqual(save.scrap, 0)
        XCTAssertEqual(save.wallTier, GameBalance.maxWallTier)
        XCTAssertEqual(save.operatorRank, GameBalance.maxOperatorRank)
        XCTAssertEqual(save.chipSlots, GameBalance.maxChipSlots)
        XCTAssertEqual(save.bestScore, 0)
    }

    func testOperatorPulseScalesWithRank() {
        XCTAssertEqual(GameBalance.operatorPulseCooldown(rank: 0), 24)
        XCTAssertLessThan(GameBalance.operatorPulseCooldown(rank: 8), GameBalance.operatorPulseCooldown(rank: 0))
        XCTAssertGreaterThan(GameBalance.operatorPulseRepair(rank: 4), GameBalance.operatorPulseRepair(rank: 0))
        XCTAssertGreaterThan(GameBalance.operatorPulseDamage(rank: 4), GameBalance.operatorPulseDamage(rank: 0))
    }

    func testMetaUpgradeHintGuidesPostRunSpending() {
        XCTAssertEqual(GameBalance.metaUpgradeHint(scrap: 0, wallTier: 0, operatorRank: 0, chipSlots: 0), "Next: Wall 24")
        XCTAssertEqual(GameBalance.metaUpgradeHint(scrap: 24, wallTier: 0, operatorRank: 0, chipSlots: 0), "Ready: Wall")
        XCTAssertEqual(GameBalance.metaUpgradeHint(scrap: 33, wallTier: GameBalance.maxWallTier, operatorRank: 0, chipSlots: 0), "Ready: Operator")
        XCTAssertEqual(
            GameBalance.metaUpgradeHint(
                scrap: 999,
                wallTier: GameBalance.maxWallTier,
                operatorRank: GameBalance.maxOperatorRank,
                chipSlots: GameBalance.maxChipSlots
            ),
            "Relay maxed"
        )
    }

    func testLoadedRoundCyclesAndExposesTags() {
        XCTAssertEqual(LoadedRound.kinetic.next(), .frost)
        XCTAssertEqual(LoadedRound.frost.next(), .arc)
        XCTAssertEqual(LoadedRound.arc.next(), .kinetic)
        XCTAssertNil(LoadedRound.kinetic.addedTag)
        XCTAssertEqual(LoadedRound.frost.addedTag, .frost)
        XCTAssertEqual(LoadedRound.arc.addedTag, .arc)
        XCTAssertGreaterThan(GameBalance.loadedRoundCooldown, 0)
        XCTAssertLessThan(GameBalance.loadedRoundCooldown, 15)
    }

    func testBuildArchetypesCoverEveryUpgrade() {
        XCTAssertEqual(UpgradeKind.cryoRounds.archetype, .frostBastion)
        XCTAssertEqual(UpgradeKind.phaseBeam.archetype, .frostBastion)
        XCTAssertEqual(UpgradeKind.plateWall.archetype, .frostBastion)
        XCTAssertEqual(UpgradeKind.sentryDrone.archetype, .droneSwarm)
        XCTAssertEqual(UpgradeKind.splitBarrel.archetype, .droneSwarm)
        XCTAssertEqual(UpgradeKind.rapidCore.archetype, .droneSwarm)
        XCTAssertEqual(UpgradeKind.hardSlugs.archetype, .stormMortar)
        XCTAssertEqual(UpgradeKind.arcMortar.archetype, .stormMortar)
        XCTAssertEqual(UpgradeKind.chainSpark.archetype, .stormMortar)
        XCTAssertEqual(UpgradeKind.railTips.archetype, .shared)
    }

    func testDominantArchetypeRequiresThresholdAndBreaksTies() {
        XCTAssertNil(GameBalance.dominantArchetype(levels: [:]))
        XCTAssertNil(GameBalance.dominantArchetype(levels: [.cryoRounds: 1]))
        XCTAssertEqual(GameBalance.dominantArchetype(levels: [.cryoRounds: 2]), .frostBastion)
        XCTAssertEqual(GameBalance.dominantArchetype(levels: [.cryoRounds: 1, .plateWall: 1]), .frostBastion)
        XCTAssertNil(GameBalance.dominantArchetype(levels: [.cryoRounds: 2, .sentryDrone: 2]))
        XCTAssertEqual(GameBalance.dominantArchetype(levels: [.cryoRounds: 3, .sentryDrone: 2]), .frostBastion)
        XCTAssertNil(GameBalance.dominantArchetype(levels: [.railTips: 6]))
    }

    func testHubVisibleTabsAreScopedToShippedSystems() {
        XCTAssertEqual(HubTab.visibleTabs, [.battle, .shop])
        XCTAssertTrue(HubTab.battle.isVisible)
        XCTAssertTrue(HubTab.shop.isVisible)
        XCTAssertFalse(HubTab.operatorDeck.isVisible)
        XCTAssertFalse(HubTab.core.isVisible)
        XCTAssertFalse(HubTab.base.isVisible)
        XCTAssertFalse(HubTab.legion.isVisible)
        XCTAssertFalse(HubTab.expedition.isVisible)
        XCTAssertTrue(Set(HubTab.visibleTabs).isSubset(of: Set(HubTab.allCases)))
    }

    func testRareSignalCoreRollUsesDeclaredChance() {
        XCTAssertGreaterThan(GameBalance.rareSignalCoreDropChance, 0)
        XCTAssertLessThan(GameBalance.rareSignalCoreDropChance, 0.2)
        XCTAssertGreaterThan(GameBalance.rareSignalCoreXPMultiplier, 1)
        XCTAssertTrue(GameBalance.isRareSignalCoreRoll(0))
        XCTAssertTrue(GameBalance.isRareSignalCoreRoll(GameBalance.rareSignalCoreDropChance - 0.001))
        XCTAssertFalse(GameBalance.isRareSignalCoreRoll(GameBalance.rareSignalCoreDropChance))
        XCTAssertFalse(GameBalance.isRareSignalCoreRoll(0.5))
    }
}
