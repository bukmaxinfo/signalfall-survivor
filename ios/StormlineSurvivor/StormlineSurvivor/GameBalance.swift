import CoreGraphics
import Foundation

struct StageEnemyRule: Equatable {
    let earliestWave: Int
    let kind: EnemyKind
    let weight: Double
}

struct StageDefinition: Equatable {
    let id: Int
    let title: String
    let briefing: String
    let threatIntel: String
    let bossName: String
    let bossRule: String
    let duration: TimeInterval
    let waveDuration: TimeInterval
    let bossAppearsAt: TimeInterval
    let maxWaves: Int
    let spawnScale: Double
    let enemyTable: [StageEnemyRule]
    let isEndless: Bool

    init(
        id: Int,
        title: String,
        briefing: String,
        threatIntel: String,
        bossName: String,
        bossRule: String,
        duration: TimeInterval,
        waveDuration: TimeInterval,
        bossAppearsAt: TimeInterval,
        maxWaves: Int,
        spawnScale: Double,
        enemyTable: [StageEnemyRule],
        isEndless: Bool = false
    ) {
        self.id = id
        self.title = title
        self.briefing = briefing
        self.threatIntel = threatIntel
        self.bossName = bossName
        self.bossRule = bossRule
        self.duration = duration
        self.waveDuration = waveDuration
        self.bossAppearsAt = bossAppearsAt
        self.maxWaves = maxWaves
        self.spawnScale = spawnScale
        self.enemyTable = enemyTable
        self.isEndless = isEndless
    }
}

struct CounterFeedback: Equatable {
    let text: String
    let isPositive: Bool
}

enum GameBalance {
    static let chapters: [StageDefinition] = [
        StageDefinition(
            id: 1,
            title: "Ghost Frequency",
            briefing: "First contact at Relay Seven.",
            threatIntel: "Explosions control fast Skitters.",
            bossName: "Doge of 404",
            bossRule: "Frost and arc bite harder.",
            duration: 145,
            waveDuration: 30,
            bossAppearsAt: 118,
            maxWaves: 5,
            spawnScale: 0.74,
            enemyTable: [
                StageEnemyRule(earliestWave: 1, kind: .walker, weight: 1.0),
                StageEnemyRule(earliestWave: 3, kind: .skitter, weight: 0.24),
                StageEnemyRule(earliestWave: 5, kind: .brute, weight: 0.12)
            ]
        ),
        StageDefinition(
            id: 2,
            title: "Broken Convoy",
            briefing: "Armored rescue rigs answer the signal.",
            threatIntel: "Arc, beam, or mortar cracks Bulwarks.",
            bossName: "Saint of Road Flares",
            bossRule: "Use arc, beam, or mortar.",
            duration: 165,
            waveDuration: 25,
            bossAppearsAt: 132,
            maxWaves: 7,
            spawnScale: 0.98,
            enemyTable: [
                StageEnemyRule(earliestWave: 1, kind: .walker, weight: 0.85),
                StageEnemyRule(earliestWave: 1, kind: .skitter, weight: 0.35),
                StageEnemyRule(earliestWave: 2, kind: .brute, weight: 0.34),
                StageEnemyRule(earliestWave: 4, kind: .bulwark, weight: 0.26)
            ]
        ),
        StageDefinition(
            id: 3,
            title: "Whiteout Array",
            briefing: "The Static starts hiding inside clean light.",
            threatIntel: "Frost and beam break White Wisps.",
            bossName: "The Pale Antenna",
            bossRule: "Frost or beam required.",
            duration: 195,
            waveDuration: 24,
            bossAppearsAt: 154,
            maxWaves: 8,
            spawnScale: 1.16,
            enemyTable: [
                StageEnemyRule(earliestWave: 1, kind: .walker, weight: 0.75),
                StageEnemyRule(earliestWave: 1, kind: .skitter, weight: 0.42),
                StageEnemyRule(earliestWave: 2, kind: .brute, weight: 0.34),
                StageEnemyRule(earliestWave: 3, kind: .bulwark, weight: 0.22),
                StageEnemyRule(earliestWave: 4, kind: .wisp, weight: 0.28)
            ]
        ),
        StageDefinition(
            id: 4,
            title: "Endless Surge",
            briefing: "The Static stops counting waves.",
            threatIntel: "Bosses recur, each tougher than the last.",
            bossName: "Recurring Echo",
            bossRule: "Push your record.",
            duration: .greatestFiniteMagnitude,
            waveDuration: 22,
            bossAppearsAt: 95,
            maxWaves: 99,
            spawnScale: 1.20,
            enemyTable: [
                StageEnemyRule(earliestWave: 1, kind: .walker, weight: 0.70),
                StageEnemyRule(earliestWave: 1, kind: .skitter, weight: 0.45),
                StageEnemyRule(earliestWave: 2, kind: .brute, weight: 0.36),
                StageEnemyRule(earliestWave: 3, kind: .bulwark, weight: 0.28),
                StageEnemyRule(earliestWave: 4, kind: .wisp, weight: 0.30)
            ],
            isEndless: true
        )
    ]

    static let endlessBossHPGrowth: CGFloat = 0.45

    static let survivalDuration: TimeInterval = chapters[0].duration
    static let startingXPRequirement = 6
    static let maxWallTier = 8
    static let maxOperatorRank = 8
    static let maxChipSlots = 6
    static let pickupCollectRadius: CGFloat = 34
    static let pickupAutoCollectMaxSpeed: CGFloat = 860
    static let testingSpeedMultipliers: [TimeInterval] = [1, 2, 4, 8, 16]
    static let shopSupplyDropScrap = 30
    static let rareSignalCoreDropChance: Double = 0.05
    static let rareSignalCoreXPMultiplier: Int = 4
    static let archetypeCommitmentThreshold: Int = 2
    static let archetypeBiasWeight: Int = 3
    static let loadedRoundCooldown: TimeInterval = 5

    static func isRareSignalCoreRoll(_ roll: Double) -> Bool {
        roll < rareSignalCoreDropChance
    }

    static func dominantArchetype(levels: [UpgradeKind: Int]) -> BuildArchetype? {
        var totals: [BuildArchetype: Int] = [:]
        for (upgrade, level) in levels where level > 0 {
            let arch = upgrade.archetype
            guard arch != .shared else { continue }
            totals[arch, default: 0] += level
        }
        let sorted = totals.sorted { $0.value > $1.value }
        guard let top = sorted.first, top.value >= archetypeCommitmentThreshold else { return nil }
        if sorted.count > 1, sorted[1].value == top.value { return nil }
        return top.key
    }

    static func stage(for chapter: Int) -> StageDefinition {
        let safeChapter = max(1, min(chapter, chapters.count))
        return chapters[safeChapter - 1]
    }

    static func nextXPRequirement(after current: Int) -> Int {
        Int((Double(current) * 1.22 + 4).rounded())
    }

    static func testingSpeedMultiplier(at index: Int) -> TimeInterval {
        guard !testingSpeedMultipliers.isEmpty else { return 1 }
        let safeIndex = max(0, min(index, testingSpeedMultipliers.count - 1))
        return testingSpeedMultipliers[safeIndex]
    }

    static func shopSupplyDropDayKey(date: Date = Date(), calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }

    static func xpProgressFraction(currentXP: Int, nextRequirement: Int) -> CGFloat {
        guard nextRequirement > 0 else { return 0 }
        let safeXP = max(0, min(currentXP, nextRequirement))
        return CGFloat(safeXP) / CGFloat(nextRequirement)
    }

    static func pickupAutoCollectAcceleration(distance: CGFloat, magnet: CGFloat) -> CGFloat {
        let safeDistance = max(0, distance)
        let magnetRange = max(1, magnet)
        let closeBoost: CGFloat = safeDistance <= magnetRange ? 1.45 : 1
        return min(1600, max(520, 520 + safeDistance * 1.6) * closeBoost)
    }

    static func startingBaseHP(wallTier: Int) -> CGFloat {
        130 + CGFloat(max(0, wallTier)) * 22
    }

    static func startingBaseArmor(wallTier: Int) -> CGFloat {
        0.04 + CGFloat(max(0, wallTier)) * 0.028
    }

    static func spawnPressure(elapsed: TimeInterval, stage: StageDefinition) -> Double {
        let rampWindow: TimeInterval = stage.id == 1 ? 190 : 160
        return (1 + elapsed / rampWindow) * stage.spawnScale
    }

    static func spawnInterval(wave: Int, pressure: Double) -> TimeInterval {
        max(0.38, 1.28 - Double(max(1, wave)) * 0.045) / max(0.1, pressure)
    }

    static func baselinePackSize(chapter: Int, wave: Int) -> Int {
        let safeWave = max(1, wave)
        switch max(1, chapter) {
        case 1:
            return safeWave >= 5 ? 2 : 1
        case 2:
            return 1 + max(0, safeWave - 1) / 4
        default:
            return 1 + safeWave / 3
        }
    }

    static func enemyDifficulty(elapsed: TimeInterval, wave: Int, chapter: Int) -> CGFloat {
        let safeChapter = max(1, chapter)
        let rampWindow: TimeInterval = safeChapter == 1 ? 210 : 170
        return (1 + CGFloat(elapsed / rampWindow))
            * (1 + CGFloat(safeChapter - 1) * 0.22)
            * (1 + CGFloat(max(0, wave - 1)) * 0.025)
    }

    static func relayFailsafeThreshold(maxHP: CGFloat) -> CGFloat {
        maxHP * 0.34
    }

    static func relayFailsafeRepair(maxHP: CGFloat, chapter: Int) -> CGFloat {
        let pct: CGFloat = chapter <= 1 ? 0.34 : 0.26
        return max(28, maxHP * pct)
    }

    static func relayFailsafeRadius(chapter: Int) -> CGFloat {
        174 + CGFloat(max(1, chapter)) * 12
    }

    static func relayFailsafeDamage(chapter: Int) -> CGFloat {
        44 + CGFloat(max(1, chapter)) * 12
    }

    static func relayFailsafeSlowDuration(chapter: Int) -> TimeInterval {
        1.8 + Double(max(0, 3 - chapter)) * 0.18
    }

    static func relayFailsafePulseCooldownCap() -> TimeInterval {
        5
    }

    static func laneThreatWarningDistance(chapter: Int) -> CGFloat {
        220 + CGFloat(max(0, chapter - 1)) * 18
    }

    static func laneThreatIntensity(distanceToWall: CGFloat, warningDistance: CGFloat) -> CGFloat {
        guard warningDistance > 0 else { return 0 }
        return max(0, min(1, 1 - max(0, distanceToWall) / warningDistance))
    }

    static func bossWarningLeadTime(chapter: Int) -> TimeInterval {
        max(8, 12 - Double(max(0, chapter - 1)) * 1.25)
    }

    static func bossWarningUrgency(timer: TimeInterval, chapter: Int) -> CGFloat {
        let leadTime = bossWarningLeadTime(chapter: chapter)
        guard leadTime > 0 else { return 0 }
        return max(0, min(1, CGFloat(1 - max(0, timer) / leadTime)))
    }

    static func reducedBaseDamage(rawDamage: CGFloat, armor: CGFloat) -> CGFloat {
        rawDamage * max(0.45, 1 - armor)
    }

    static func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite else { return "00:00" }
        let safe = max(0, Int(seconds.rounded(.down)))
        return String(format: "%02d:%02d", safe / 60, safe % 60)
    }

    static func damageMultiplier(for kind: EnemyKind, tags: Set<DamageTag>) -> CGFloat {
        if kind == .bulwark {
            if tags.contains(.beam) || tags.contains(.arc) || tags.contains(.explosive) {
                return 1.12
            }
            return 0.62
        }

        if kind == .wisp {
            if tags.contains(.frost) || tags.contains(.beam) {
                return 1.28
            }
            if tags.contains(.explosive) {
                return 0.55
            }
        }

        if kind == .boss {
            var multiplier: CGFloat = 0.92
            if tags.contains(.frost) { multiplier += 0.12 }
            if tags.contains(.arc) { multiplier += 0.14 }
            if tags.contains(.beam) { multiplier += 0.12 }
            return min(multiplier, 1.35)
        }

        if kind == .skitter, tags.contains(.explosive) {
            return 1.18
        }

        return 1
    }

    static func counterFeedback(for kind: EnemyKind, tags: Set<DamageTag>) -> CounterFeedback? {
        switch kind {
        case .bulwark:
            if tags.contains(.beam) || tags.contains(.arc) || tags.contains(.explosive) {
                return CounterFeedback(text: "CRACKED", isPositive: true)
            }
            return CounterFeedback(text: "ARMORED", isPositive: false)
        case .wisp:
            if tags.contains(.frost) || tags.contains(.beam) {
                return CounterFeedback(text: "LOCKED", isPositive: true)
            }
            if tags.contains(.explosive) {
                return CounterFeedback(text: "PHASED", isPositive: false)
            }
        case .boss:
            let multiplier = damageMultiplier(for: kind, tags: tags)
            if multiplier >= 1.18 {
                return CounterFeedback(text: "COUNTER", isPositive: true)
            }
            if multiplier < 1 {
                return CounterFeedback(text: "RESIST", isPositive: false)
            }
        case .skitter:
            if tags.contains(.explosive) {
                return CounterFeedback(text: "STAGGER", isPositive: true)
            }
        case .walker, .brute:
            break
        }
        return nil
    }

    static func wallUpgradeCost(for tier: Int) -> Int {
        24 + max(0, tier) * 22
    }

    static func operatorUpgradeCost(for rank: Int) -> Int {
        32 + max(0, rank) * 28
    }

    static func chipUpgradeCost(for slots: Int) -> Int {
        42 + max(0, slots) * 34
    }

    static func operatorPulseCooldown(rank: Int) -> TimeInterval {
        max(14, 24 - Double(max(0, rank)) * 1.1)
    }

    static func operatorPulseRepair(rank: Int) -> CGFloat {
        24 + CGFloat(max(0, rank)) * 4
    }

    static func operatorPulseDamage(rank: Int) -> CGFloat {
        96 + CGFloat(max(0, rank)) * 13
    }

    static func scrapAward(score: Int, chapter: Int, victory: Bool) -> Int {
        let scorePart = max(8, score / 220)
        let chapterBonus = max(1, chapter) * (victory ? 22 : 11)
        return min(240, scorePart + chapterBonus)
    }

    static func metaUpgradeHint(scrap: Int, wallTier: Int, operatorRank: Int, chipSlots: Int) -> String {
        let options: [(name: String, cost: Int)] = [
            wallTier < maxWallTier ? ("Wall", wallUpgradeCost(for: wallTier)) : nil,
            operatorRank < maxOperatorRank ? ("Operator", operatorUpgradeCost(for: operatorRank)) : nil,
            chipSlots < maxChipSlots ? ("Chip", chipUpgradeCost(for: chipSlots)) : nil
        ].compactMap { $0 }

        guard !options.isEmpty else { return "Relay maxed" }
        if let affordable = options.filter({ scrap >= $0.cost }).min(by: { $0.cost < $1.cost }) {
            return "Ready: \(affordable.name)"
        }

        let next = options.min(by: { $0.cost < $1.cost }) ?? options[0]
        return "Next: \(next.name) \(next.cost)"
    }
}
