import Foundation
import SpriteKit

enum DamageTag: Hashable {
    case kinetic
    case frost
    case arc
    case explosive
    case drone
    case beam
}

enum LoadedRound: CaseIterable, Hashable {
    case kinetic
    case frost
    case arc

    func next() -> LoadedRound {
        switch self {
        case .kinetic: return .frost
        case .frost: return .arc
        case .arc: return .kinetic
        }
    }

    var label: String {
        switch self {
        case .kinetic: return "K"
        case .frost: return "F"
        case .arc: return "A"
        }
    }

    var addedTag: DamageTag? {
        switch self {
        case .kinetic: return nil
        case .frost: return .frost
        case .arc: return .arc
        }
    }

    var color: SKColor {
        switch self {
        case .kinetic: return SKColor(white: 0.92, alpha: 1)
        case .frost: return SKColor(red: 0.45, green: 0.85, blue: 1, alpha: 1)
        case .arc: return SKColor(red: 1, green: 0.88, blue: 0.36, alpha: 1)
        }
    }
}

enum EnemyTrait: Hashable {
    case fast
    case armored
    case unstable
    case siege
    case boss
}

enum EnemyKind: CaseIterable {
    case walker
    case skitter
    case brute
    case bulwark
    case wisp
    case boss

    var color: SKColor {
        switch self {
        case .walker: return SKColor(red: 0.49, green: 0.91, blue: 0.34, alpha: 1)
        case .skitter: return SKColor(red: 0.25, green: 0.84, blue: 1, alpha: 1)
        case .brute: return SKColor(red: 1, green: 0.50, blue: 0.35, alpha: 1)
        case .bulwark: return SKColor(red: 1, green: 0.77, blue: 0.33, alpha: 1)
        case .wisp: return SKColor(red: 0.66, green: 0.75, blue: 1, alpha: 1)
        case .boss: return SKColor(red: 1, green: 0.66, blue: 0.30, alpha: 1)
        }
    }

    var displayName: String {
        switch self {
        case .walker: return "Receiver"
        case .skitter: return "Skitter"
        case .brute: return "Brute"
        case .bulwark: return "Bulwark"
        case .wisp: return "White Wisp"
        case .boss: return "Signal Doge"
        }
    }

    var textureName: String {
        switch self {
        case .walker: return "Walker"
        case .skitter: return "Skitter"
        case .brute: return "Brute"
        case .bulwark: return "Bulwark"
        case .wisp: return "Wisp"
        case .boss: return "Boss"
        }
    }

    var traits: Set<EnemyTrait> {
        switch self {
        case .walker: return []
        case .skitter: return [.fast]
        case .brute: return [.siege]
        case .bulwark: return [.armored, .siege]
        case .wisp: return [.fast, .unstable]
        case .boss: return [.boss, .armored, .siege]
        }
    }
}

enum HubTab: String, CaseIterable, Hashable {
    case shop
    case operatorDeck
    case core
    case battle
    case base
    case legion
    case expedition

    static let visibleTabs: [HubTab] = [.battle, .shop]

    var isVisible: Bool { Self.visibleTabs.contains(self) }

    var shortTitle: String {
        switch self {
        case .shop: return "Shop"
        case .operatorDeck: return "Warden"
        case .core: return "Core"
        case .battle: return "Battle"
        case .base: return "Base"
        case .legion: return "Legion"
        case .expedition: return "Field"
        }
    }

    var title: String {
        switch self {
        case .shop: return "Resource Exchange"
        case .operatorDeck: return "Operator Loadout"
        case .core: return "Signal Core"
        case .battle: return "Combat Sortie"
        case .base: return "Relay Base"
        case .legion: return "Legion Hall"
        case .expedition: return "Expedition Map"
        }
    }

    var iconTextureName: String {
        switch self {
        case .shop: return "HubShop"
        case .operatorDeck: return "HubWarden"
        case .core: return "HubCore"
        case .battle: return "HubBattle"
        case .base: return "HubBase"
        case .legion: return "HubLegion"
        case .expedition: return "HubField"
        }
    }

    var detail: String {
        switch self {
        case .shop: return "Supply packs, crates, daily deals, and hard currency."
        case .operatorDeck: return "Portrait, armor plan, equipment forge, gems, and inventory."
        case .core: return "Active skills, card decks, talent loadout, and disabled slots."
        case .battle: return "Chapter select, difficulty, rewards, and deploy cost."
        case .base: return "Facilities for research, training, meals, defenses, and expeditions."
        case .legion: return "Guild hall, donations, shop, missions, and challenge rooms."
        case .expedition: return "Map nodes, patrol crates, daily ops, and long-run rewards."
        }
    }

    var systemCards: [String] {
        switch self {
        case .shop:
            return ["Resource Packs", "Supply Crates", "Daily Deals", "Recharge"]
        case .operatorDeck:
            return ["Operator", "Equipment", "Gems", "Inventory"]
        case .core:
            return ["Skill Deck", "Talent Cards", "Core Form", "Loadout Slots"]
        case .battle:
            return ["Chapter", "Difficulty", "Clear Rewards", "Deploy"]
        case .base:
            return ["Research", "Training", "Defense", "Expedition"]
        case .legion:
            return ["Legion Hall", "Donations", "Legion Shop", "Challenges"]
        case .expedition:
            return ["Patrol Map", "Daily Ops", "Event Nodes", "Reward Chests"]
        }
    }

    var hasNotificationBadge: Bool {
        switch self {
        case .shop, .operatorDeck, .base, .legion, .expedition:
            return true
        case .core, .battle:
            return false
        }
    }
}

enum BuildArchetype: String, CaseIterable, Hashable {
    case frostBastion
    case droneSwarm
    case stormMortar
    case shared

    var title: String {
        switch self {
        case .frostBastion: return "Frost Bastion"
        case .droneSwarm: return "Drone Swarm"
        case .stormMortar: return "Storm Mortar"
        case .shared: return "Versatile"
        }
    }
}

enum UpgradeKind: CaseIterable, Hashable {
    case rapidCore
    case hardSlugs
    case splitBarrel
    case railTips
    case cryoRounds
    case sentryDrone
    case arcMortar
    case chainSpark
    case phaseBeam
    case plateWall

    var archetype: BuildArchetype {
        switch self {
        case .cryoRounds, .phaseBeam, .plateWall: return .frostBastion
        case .sentryDrone, .splitBarrel, .rapidCore: return .droneSwarm
        case .hardSlugs, .arcMortar, .chainSpark: return .stormMortar
        case .railTips: return .shared
        }
    }

    var title: String {
        switch self {
        case .rapidCore: return "Rapid Core"
        case .hardSlugs: return "Hard Slugs"
        case .splitBarrel: return "Split Barrel"
        case .railTips: return "Rail Tips"
        case .cryoRounds: return "Cryo Rounds"
        case .sentryDrone: return "Sentry Drone"
        case .arcMortar: return "Arc Mortar"
        case .chainSpark: return "Chain Spark"
        case .phaseBeam: return "Phase Beam"
        case .plateWall: return "Plate Wall"
        }
    }

    var detail: String {
        switch self {
        case .rapidCore: return "Fire faster"
        case .hardSlugs: return "More damage"
        case .splitBarrel: return "Side shots"
        case .railTips: return "Piercing ammo"
        case .cryoRounds: return "Slow Wisps and bosses"
        case .sentryDrone: return "Orbit support"
        case .arcMortar: return "Blast armor clusters"
        case .chainSpark: return "Arc jumps through armor"
        case .phaseBeam: return "Sweep Wisps and armor"
        case .plateWall: return "Repair armor"
        }
    }

    var maxLevel: Int {
        switch self {
        case .plateWall: return 5
        case .sentryDrone, .arcMortar, .phaseBeam: return 4
        default: return 6
        }
    }

    var color: SKColor {
        switch self {
        case .rapidCore: return SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1)
        case .hardSlugs: return SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1)
        case .splitBarrel: return SKColor(red: 0.25, green: 0.84, blue: 1, alpha: 1)
        case .railTips: return SKColor.white
        case .cryoRounds: return SKColor(red: 0.45, green: 0.85, blue: 1, alpha: 1)
        case .sentryDrone: return SKColor(red: 0.62, green: 0.52, blue: 1, alpha: 1)
        case .arcMortar: return SKColor(red: 1, green: 0.50, blue: 0.35, alpha: 1)
        case .chainSpark: return SKColor(red: 1, green: 0.88, blue: 0.36, alpha: 1)
        case .phaseBeam: return SKColor(red: 0.88, green: 0.96, blue: 1, alpha: 1)
        case .plateWall: return SKColor(red: 1, green: 0.35, blue: 0.40, alpha: 1)
        }
    }

    var iconTextureName: String {
        switch self {
        case .rapidCore: return "IconRapidCore"
        case .hardSlugs: return "IconHardSlugs"
        case .splitBarrel: return "IconSplitBarrel"
        case .railTips: return "IconRailTips"
        case .cryoRounds: return "IconCryoRounds"
        case .sentryDrone: return "IconSentryDrone"
        case .arcMortar: return "IconArcMortar"
        case .chainSpark: return "IconChainSpark"
        case .phaseBeam: return "IconPhaseBeam"
        case .plateWall: return "IconPlateWall"
        }
    }
}

struct UpgradeRequirement: Equatable {
    let upgrade: UpgradeKind
    let level: Int
}

enum SynthesisKind: CaseIterable, Hashable {
    case stormLance
    case glacialArray
    case droneHive
    case bastionCircuit
    case dawnPrism

    var title: String {
        switch self {
        case .stormLance: return "Storm Lance"
        case .glacialArray: return "Glacial Array"
        case .droneHive: return "Drone Hive"
        case .bastionCircuit: return "Bastion Circuit"
        case .dawnPrism: return "Dawn Prism"
        }
    }

    var detail: String {
        switch self {
        case .stormLance: return "Piercing arc rifle"
        case .glacialArray: return "Frost mortar field"
        case .droneHive: return "Extra drone swarm"
        case .bastionCircuit: return "Wall repairs under fire"
        case .dawnPrism: return "Beam burns unstable targets"
        }
    }

    var requirements: [UpgradeRequirement] {
        switch self {
        case .stormLance:
            return [
                UpgradeRequirement(upgrade: .hardSlugs, level: 2),
                UpgradeRequirement(upgrade: .railTips, level: 2),
                UpgradeRequirement(upgrade: .chainSpark, level: 1)
            ]
        case .glacialArray:
            return [
                UpgradeRequirement(upgrade: .cryoRounds, level: 2),
                UpgradeRequirement(upgrade: .arcMortar, level: 2)
            ]
        case .droneHive:
            return [
                UpgradeRequirement(upgrade: .sentryDrone, level: 2),
                UpgradeRequirement(upgrade: .splitBarrel, level: 2),
                UpgradeRequirement(upgrade: .rapidCore, level: 1)
            ]
        case .bastionCircuit:
            return [
                UpgradeRequirement(upgrade: .plateWall, level: 2),
                UpgradeRequirement(upgrade: .chainSpark, level: 2)
            ]
        case .dawnPrism:
            return [
                UpgradeRequirement(upgrade: .phaseBeam, level: 2),
                UpgradeRequirement(upgrade: .cryoRounds, level: 1),
                UpgradeRequirement(upgrade: .railTips, level: 1)
            ]
        }
    }

    static func unlocked(by levels: [UpgradeKind: Int]) -> [SynthesisKind] {
        allCases.filter { synthesis in
            synthesis.requirements.allSatisfy { requirement in
                levels[requirement.upgrade, default: 0] >= requirement.level
            }
        }
    }
}

struct PlayerStats {
    var damage: CGFloat = 20
    var fireRate: CGFloat = 1.05
    var split: Int = 0
    var pierce: Int = 0
    var frost: CGFloat = 0
    var drones: Int = 0
    var mortar: Int = 0
    var chain: Int = 0
    var beam: Int = 0
    var signalMagnet: CGFloat = 176
    var upgradeLevels: [UpgradeKind: Int] = [:]
    var synthesis: Set<SynthesisKind> = []
    var loadedRound: LoadedRound = .kinetic
    var loadedRoundCooldown: TimeInterval = 0

    func level(of upgrade: UpgradeKind) -> Int {
        upgradeLevels[upgrade, default: 0]
    }

    mutating func recordUpgrade(_ upgrade: UpgradeKind) {
        upgradeLevels[upgrade, default: 0] += 1
    }
}

struct RelaySave: Codable, Equatable {
    var highestUnlockedChapter: Int = 1
    var scrap: Int = 0
    var wallTier: Int = 0
    var operatorRank: Int = 0
    var chipSlots: Int = 0
    var bestScore: Int = 0
    var shopSupplyDropDay: String = ""

    static let storageKey = "signalfall.relaySave.v1"

    enum CodingKeys: String, CodingKey {
        case highestUnlockedChapter
        case scrap
        case wallTier
        case operatorRank
        case chipSlots
        case bestScore
        case shopSupplyDropDay
    }

    init(
        highestUnlockedChapter: Int = 1,
        scrap: Int = 0,
        wallTier: Int = 0,
        operatorRank: Int = 0,
        chipSlots: Int = 0,
        bestScore: Int = 0,
        shopSupplyDropDay: String = ""
    ) {
        self.highestUnlockedChapter = highestUnlockedChapter
        self.scrap = scrap
        self.wallTier = wallTier
        self.operatorRank = operatorRank
        self.chipSlots = chipSlots
        self.bestScore = bestScore
        self.shopSupplyDropDay = shopSupplyDropDay
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        highestUnlockedChapter = try container.decodeIfPresent(Int.self, forKey: .highestUnlockedChapter) ?? 1
        scrap = try container.decodeIfPresent(Int.self, forKey: .scrap) ?? 0
        wallTier = try container.decodeIfPresent(Int.self, forKey: .wallTier) ?? 0
        operatorRank = try container.decodeIfPresent(Int.self, forKey: .operatorRank) ?? 0
        chipSlots = try container.decodeIfPresent(Int.self, forKey: .chipSlots) ?? 0
        bestScore = try container.decodeIfPresent(Int.self, forKey: .bestScore) ?? 0
        shopSupplyDropDay = try container.decodeIfPresent(String.self, forKey: .shopSupplyDropDay) ?? ""
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(highestUnlockedChapter, forKey: .highestUnlockedChapter)
        try container.encode(scrap, forKey: .scrap)
        try container.encode(wallTier, forKey: .wallTier)
        try container.encode(operatorRank, forKey: .operatorRank)
        try container.encode(chipSlots, forKey: .chipSlots)
        try container.encode(bestScore, forKey: .bestScore)
        try container.encode(shopSupplyDropDay, forKey: .shopSupplyDropDay)
    }

    static func load(defaults: UserDefaults = .standard) -> RelaySave {
        guard let data = defaults.data(forKey: storageKey),
              let save = try? JSONDecoder().decode(RelaySave.self, from: data) else {
            return RelaySave()
        }
        return save.normalized()
    }

    func write(defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(normalized()) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }

    func normalized() -> RelaySave {
        var copy = self
        copy.highestUnlockedChapter = max(1, min(copy.highestUnlockedChapter, GameBalance.chapters.count))
        copy.scrap = max(0, copy.scrap)
        copy.wallTier = max(0, min(copy.wallTier, GameBalance.maxWallTier))
        copy.operatorRank = max(0, min(copy.operatorRank, GameBalance.maxOperatorRank))
        copy.chipSlots = max(0, min(copy.chipSlots, GameBalance.maxChipSlots))
        copy.bestScore = max(0, copy.bestScore)
        return copy
    }
}

struct Enemy {
    let id: Int
    let node: SKShapeNode
    let healthFill: SKShapeNode
    let kind: EnemyKind
    var hp: CGFloat
    var maxHP: CGFloat
    var speed: CGFloat
    var damage: CGFloat
    var radius: CGFloat
    var xp: Int
    var traits: Set<EnemyTrait>
    var slow: TimeInterval = 0
    var wobble: CGFloat = .random(in: 0...(.pi * 2))
}

struct Bullet {
    let node: SKShapeNode
    var velocity: CGVector
    var damage: CGFloat
    var radius: CGFloat
    var pierce: Int
    var frost: CGFloat
    var chain: Int
    var tags: Set<DamageTag>
    var life: TimeInterval
    var hitIDs: Set<Int> = []
}

struct Pickup {
    let node: SKShapeNode
    var velocity: CGVector
    var value: Int
    var life: TimeInterval
    var isRare: Bool = false
}

struct Particle {
    let node: SKShapeNode
    var velocity: CGVector
    var life: TimeInterval
    var maxLife: TimeInterval
}

struct FloatingText {
    let node: SKLabelNode
    var life: TimeInterval
}

struct Drone {
    let node: SKNode
    var angle: CGFloat
    var fireTimer: TimeInterval
}

struct Blast {
    let node: SKShapeNode
    var radius: CGFloat
    var damage: CGFloat
    var frost: CGFloat
    var tags: Set<DamageTag>
    var life: TimeInterval
    var applied: Bool
}

struct ChainBolt {
    let node: SKShapeNode
    var life: TimeInterval
}

struct RainDrop {
    let node: SKShapeNode
    var speed: CGFloat
}
