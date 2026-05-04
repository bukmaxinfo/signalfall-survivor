import SpriteKit
import UIKit

private enum MetaUpgradeType {
    case wall
    case `operator`
    case chip
}

private struct HubPanelCard {
    let title: String
    let detail: String
    let action: String?
    let state: String
    let isHighlighted: Bool
    let isEnabled: Bool
}

final class GameScene: SKScene {
    private let worldLayer = SKNode()
    private let hudLayer = SKNode()
    private let overlayLayer = SKNode()
    private var ambienceNode: SKAudioNode?

    private var configured = false
    private var lastUpdateTime: TimeInterval = 0
    private var elapsed: TimeInterval = 0
    private var running = false
    private var pausedByUser = false
    private var upgradeOpen = false
    private var gameOver = false
    private var victory = false
    private var testingSpeedIndex = 0

    private var wave = 1
    private var score = 0
    private var level = 1
    private var xp = 0
    private var xpNext = GameBalance.startingXPRequirement
    private var pendingUpgrades = 0
    private var selectedChapter = 1
    private var selectedHubTab: HubTab = .battle
    private var currentStage = GameBalance.stage(for: 1)
    private var save = RelaySave.load()
    private var spawnTimer: TimeInterval = 0.7
    private var bossTimer: TimeInterval = GameBalance.stage(for: 1).bossAppearsAt
    private var bossSpawned = false
    private var bossDefeated = false
    private var bossEnemyID: Int?
    private var bossWarningShown = false
    private var endlessBossWave = 0
    private var bossWarningLaneX: CGFloat?
    private var bossWarningNode: SKNode?
    private var runRewardClaimed = false
    private var relayFailsafeAvailable = true
    private var fireTimer: TimeInterval = 0
    private var mortarTimer: TimeInterval = 1.6
    private var beamTimer: TimeInterval = 2.2
    private var operatorPulseTimer: TimeInterval = 0
    private var nextEnemyID = 0
    private var lastShootSoundAt: TimeInterval = -10
    private var lastHitSoundAt: TimeInterval = -10
    private var lastDownSoundAt: TimeInterval = -10
    private var lastPickupSoundAt: TimeInterval = -10
    private var lastBreachSoundAt: TimeInterval = -10
    private var counterFeedbackCooldowns: [Int: TimeInterval] = [:]

    private var baseHP: CGFloat = 100
    private var baseMaxHP: CGFloat = 100
    private var baseArmor: CGFloat = 0
    private var baseHealthFill = SKShapeNode()
    private var xpProgressBack = SKShapeNode()
    private var xpProgressFill = SKShapeNode()
    private var xpProgressLabel = SKLabelNode(fontNamed: "AvenirNext-DemiBold")

    private var player = PlayerStats()
    private var playerNode = SKNode()
    private var focusX: CGFloat?
    private var focusReticle = SKShapeNode()
    private var laneWarningNodes: [SKShapeNode] = []

    private var enemies: [Enemy] = []
    private var bullets: [Bullet] = []
    private var pickups: [Pickup] = []
    private var particles: [Particle] = []
    private var floaters: [FloatingText] = []
    private var drones: [Drone] = []
    private var blasts: [Blast] = []
    private var chains: [ChainBolt] = []
    private var rainDrops: [RainDrop] = []
    private var currentUpgradeChoices: [UpgradeKind] = []

    private var timeLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private var waveLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private var scoreLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private var baseLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private var levelLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private var moduleLabel = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
    private var chapterLabel = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
    private var bossMeterBack = SKShapeNode()
    private var bossMeterFill = SKShapeNode()
    private var bossMeterLabel = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
    private var operatorPulseFill = SKShapeNode()
    private var operatorPulseIcon = SKSpriteNode(imageNamed: "IconOperatorPulse")
    private var operatorPulseLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private var testingSpeedLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private var loadedRoundBack = SKShapeNode()
    private var loadedRoundLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private var loadedRoundCooldownLabel = SKLabelNode(fontNamed: "AvenirNext-DemiBold")

    private var baseY: CGFloat { max(86, size.height * 0.105) }
    private var wallTopY: CGFloat { baseY + 44 }
    private var playerY: CGFloat { wallTopY + 48 }
    private var testingSpeedMultiplier: TimeInterval {
        #if DEBUG
        return GameBalance.testingSpeedMultiplier(at: testingSpeedIndex)
        #else
        return 1
        #endif
    }

    override init(size: CGSize = CGSize(width: 390, height: 844)) {
        super.init(size: size)
        scaleMode = .resizeFill
        anchorPoint = .zero
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        scaleMode = .resizeFill
        anchorPoint = .zero
    }

    override func didMove(to view: SKView) {
        guard !configured else { return }
        configured = true
        backgroundColor = SKColor(red: 0.04, green: 0.06, blue: 0.09, alpha: 1)
        view.isMultipleTouchEnabled = false

        addChild(worldLayer)
        addChild(hudLayer)
        addChild(overlayLayer)
        hudLayer.zPosition = 100
        overlayLayer.zPosition = 200

        resetGame()
        startAmbienceIfNeeded()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        guard configured else { return }
        resetGame()
    }

    override func update(_ currentTime: TimeInterval) {
        if lastUpdateTime == 0 {
            lastUpdateTime = currentTime
            return
        }

        let frameDelta = min(1.0 / 30.0, currentTime - lastUpdateTime)
        lastUpdateTime = currentTime

        updateRain(delta: frameDelta)
        updateParticles(delta: frameDelta)
        updateFloaters(delta: frameDelta)
        updateChains(delta: frameDelta)

        guard running, !pausedByUser, !upgradeOpen, !gameOver, !victory else { return }

        var remainingSimulationTime = frameDelta * testingSpeedMultiplier
        let maxSimulationStep: TimeInterval = 1.0 / 30.0
        while remainingSimulationTime > 0,
              running,
              !pausedByUser,
              !upgradeOpen,
              !gameOver,
              !victory {
            let step = min(maxSimulationStep, remainingSimulationTime)
            updateSimulation(delta: step)
            remainingSimulationTime -= step
        }

        updateHUD()
    }

    func updateSimulation(delta: TimeInterval) {
        elapsed += delta
        wave = min(currentStage.maxWaves, 1 + Int(elapsed / currentStage.waveDuration))
        bossTimer -= delta
        operatorPulseTimer = max(0, operatorPulseTimer - delta)
        player.loadedRoundCooldown = max(0, player.loadedRoundCooldown - delta)

        updatePlayer(delta: delta)
        updateDrones(delta: delta)
        updateShooting(delta: delta)
        updateMortar(delta: delta)
        updateBeam(delta: delta)
        updateSynthesisPassives(delta: delta)
        updateBullets(delta: delta)
        updateEnemies(delta: delta)
        updateLaneWarnings()
        updatePickups(delta: delta)
        updateBlasts(delta: delta)
        runSpawnDirector(delta: delta)
        updateStageCompletion()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let point = touches.first?.location(in: self) else { return }

        if let action = actionName(at: point) {
            handleAction(action)
            return
        }

        if canStartFromArenaTap {
            startGame()
            setFocusX(point.x)
            return
        }

        if acceptsArenaFocus {
            setFocusX(point.x)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard acceptsArenaFocus else { return }
        guard let point = touches.first?.location(in: self) else { return }
        setFocusX(point.x)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard acceptsArenaFocus else { return }
        guard let point = touches.first?.location(in: self) else { return }
        setFocusX(point.x)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
    }
}

private extension GameScene {
    var canStartFromArenaTap: Bool {
        !running && !pausedByUser && !upgradeOpen && !gameOver && !victory && overlayLayer.children.isEmpty
    }

    var acceptsArenaFocus: Bool {
        running && !pausedByUser && !upgradeOpen && !gameOver && !victory && overlayLayer.children.isEmpty
    }

    func resetGame() {
        worldLayer.removeAllChildren()
        hudLayer.removeAllChildren()
        overlayLayer.removeAllChildren()

        enemies.removeAll()
        bullets.removeAll()
        pickups.removeAll()
        particles.removeAll()
        floaters.removeAll()
        drones.removeAll()
        blasts.removeAll()
        chains.removeAll()
        rainDrops.removeAll()
        currentUpgradeChoices.removeAll()
        laneWarningNodes.removeAll()
        counterFeedbackCooldowns.removeAll()

        save = RelaySave.load()
        selectedChapter = max(1, min(selectedChapter, save.highestUnlockedChapter))
        currentStage = GameBalance.stage(for: selectedChapter)
        elapsed = 0
        running = false
        pausedByUser = false
        upgradeOpen = false
        gameOver = false
        victory = false
        bossSpawned = false
        bossDefeated = false
        bossEnemyID = nil
        bossWarningShown = false
        bossWarningLaneX = nil
        bossWarningNode = nil
        runRewardClaimed = false
        relayFailsafeAvailable = true
        endlessBossWave = 0
        wave = 1
        score = 0
        level = 1
        xp = 0
        xpNext = GameBalance.startingXPRequirement
        pendingUpgrades = 0
        spawnTimer = 0.7
        bossTimer = currentStage.bossAppearsAt
        fireTimer = 0
        mortarTimer = 1.6
        beamTimer = 2.2
        operatorPulseTimer = 0
        nextEnemyID = 0
        lastShootSoundAt = -10
        lastHitSoundAt = -10
        lastDownSoundAt = -10
        lastPickupSoundAt = -10
        lastBreachSoundAt = -10
        baseMaxHP = GameBalance.startingBaseHP(wallTier: save.wallTier)
        baseHP = baseMaxHP
        baseArmor = GameBalance.startingBaseArmor(wallTier: save.wallTier)
        player = PlayerStats()
        player.damage += CGFloat(save.operatorRank) * 2.4
        player.fireRate += CGFloat(save.operatorRank) * 0.045 + CGFloat(save.chipSlots) * 0.035
        player.signalMagnet += CGFloat(save.chipSlots) * 16
        focusX = size.width / 2
        focusReticle.removeFromParent()

        buildBackground()
        buildBase()
        buildPlayer()
        buildHUD()
        updateHUD()

        showOpeningScene()
    }

    func startGame() {
        if gameOver || victory {
            resetGame()
        }
        running = true
        pausedByUser = false
        upgradeOpen = false
        runRewardClaimed = false
        hudLayer.isHidden = false
        overlayLayer.removeAllChildren()
        setFocusX(focusX ?? size.width / 2)
        playSound("deploy.wav")
    }

    func togglePause() {
        guard running, !upgradeOpen, !gameOver, !victory else { return }
        pausedByUser.toggle()
        if pausedByUser {
            showMessage(title: "Paused", detail: "The Static is still listening.", buttonTitle: "Resume")
        } else {
            overlayLayer.removeAllChildren()
        }
    }

    func handleAction(_ action: String) {
        if action == "start" {
            if pausedByUser {
                togglePause()
            } else {
                startGame()
            }
            return
        }

        if action == "pause" {
            togglePause()
            return
        }

        if action == "restart" {
            resetGame()
            return
        }

        if action == "cycleSpeed" {
            cycleTestingSpeed()
            return
        }

        if action == "cycleRound" {
            cycleLoadedRound()
            return
        }

        if action == "operatorPulse" {
            triggerOperatorPulse()
            return
        }

        if action == "chapterPrev" {
            guard selectedChapter > 1 else { return }
            selectedChapter = max(1, selectedChapter - 1)
            currentStage = GameBalance.stage(for: selectedChapter)
            showOpeningScene()
            return
        }

        if action == "chapterNext" {
            guard selectedChapter < save.highestUnlockedChapter else { return }
            selectedChapter = min(save.highestUnlockedChapter, selectedChapter + 1)
            currentStage = GameBalance.stage(for: selectedChapter)
            showOpeningScene()
            return
        }

        if action.hasPrefix("hub:"),
           let tab = HubTab(rawValue: action.replacingOccurrences(of: "hub:", with: "")),
           tab.isVisible {
            selectedHubTab = tab
            showOpeningScene()
            return
        }

        if action == "upgradeWall" {
            purchaseMetaUpgrade(.wall)
            return
        }

        if action == "upgradeOperator" {
            purchaseMetaUpgrade(.operator)
            return
        }

        if action == "upgradeChip" {
            purchaseMetaUpgrade(.chip)
            return
        }

        if action == "claimShopDrop" {
            claimShopSupplyDrop()
            return
        }

        if action.hasPrefix("upgrade:"),
           let index = Int(action.replacingOccurrences(of: "upgrade:", with: "")),
           currentUpgradeChoices.indices.contains(index) {
            applyUpgrade(currentUpgradeChoices[index])
            pendingUpgrades = max(0, pendingUpgrades - 1)
            if pendingUpgrades > 0 {
                openUpgradePanel()
            } else {
                upgradeOpen = false
                overlayLayer.removeAllChildren()
            }
            updateHUD()
        }
    }

    func cycleTestingSpeed() {
        testingSpeedIndex = (testingSpeedIndex + 1) % max(1, GameBalance.testingSpeedMultipliers.count)
        updateHUD()
    }

    func claimShopSupplyDrop() {
        guard !running else { return }
        let today = GameBalance.shopSupplyDropDayKey()
        guard save.shopSupplyDropDay != today else {
            addFloatingText("SUPPLY CLAIMED", at: CGPoint(x: size.width / 2, y: size.height / 2 - 210), color: SKColor(white: 0.80, alpha: 1))
            return
        }

        save.scrap += GameBalance.shopSupplyDropScrap
        save.shopSupplyDropDay = today
        save = save.normalized()
        save.write()
        playSound("core_pickup.wav")
        showOpeningScene()
    }

    func actionName(at point: CGPoint) -> String? {
        for node in nodes(at: point) {
            var cursor: SKNode? = node
            while let current = cursor {
                if let name = current.name {
                    return name
                }
                cursor = current.parent
            }
        }
        return nil
    }
}

private extension GameScene {
    func buildBackground() {
        let backdrop = SKSpriteNode(imageNamed: "Backdrop")
        backdrop.anchorPoint = .zero
        backdrop.position = .zero
        backdrop.size = size
        backdrop.zPosition = -60
        worldLayer.addChild(backdrop)

        let sky = SKShapeNode(rect: CGRect(origin: .zero, size: size))
        sky.fillColor = SKColor(red: 0.05, green: 0.08, blue: 0.11, alpha: 0.34)
        sky.strokeColor = .clear
        sky.zPosition = -50
        worldLayer.addChild(sky)

        for index in 0..<7 {
            let path = CGMutablePath()
            let y = size.height * 0.28 + CGFloat(index) * 52
            path.move(to: CGPoint(x: 0, y: y))
            for step in stride(from: CGFloat(0), through: size.width, by: 70) {
                let waveOffset = CGFloat(sin(Double((step * 0.018) + CGFloat(index)))) * 14
                path.addLine(to: CGPoint(x: step, y: y + waveOffset))
            }
            path.addLine(to: CGPoint(x: size.width, y: 0))
            path.addLine(to: .zero)
            path.closeSubpath()

            let haze = SKShapeNode(path: path)
            haze.fillColor = SKColor(red: 0.10, green: 0.34, blue: 0.38, alpha: 0.055)
            haze.strokeColor = .clear
            haze.zPosition = -45 + CGFloat(index)
            worldLayer.addChild(haze)
        }

        let rainCount = max(40, Int(size.width / 7))
        for _ in 0..<rainCount {
            let length = CGFloat.random(in: 18...44)
            let path = CGMutablePath()
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: -length * 0.22, y: length))
            let rain = SKShapeNode(path: path)
            rain.strokeColor = SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: CGFloat.random(in: 0.09...0.26))
            rain.lineWidth = 1
            rain.position = CGPoint(x: CGFloat.random(in: -80...size.width + 80), y: CGFloat.random(in: 0...size.height))
            rain.zPosition = 90
            rainDrops.append(RainDrop(node: rain, speed: CGFloat.random(in: 420...760)))
            worldLayer.addChild(rain)
        }
    }

    func buildBase() {
        let floor = SKShapeNode(rect: CGRect(x: 0, y: 0, width: size.width, height: baseY))
        floor.fillColor = SKColor(red: 0.08, green: 0.10, blue: 0.13, alpha: 1)
        floor.strokeColor = .clear
        floor.zPosition = -5
        worldLayer.addChild(floor)

        let wall = SKShapeNode(rect: CGRect(x: -8, y: baseY, width: size.width + 16, height: 46))
        wall.fillColor = SKColor(red: 0.13, green: 0.18, blue: 0.22, alpha: 1)
        wall.strokeColor = SKColor(white: 1, alpha: 0.16)
        wall.lineWidth = 2
        wall.zPosition = 4
        worldLayer.addChild(wall)

        let blockWidth: CGFloat = 54
        var x: CGFloat = -10
        while x < size.width + 20 {
            let block = SKShapeNode(rectOf: CGSize(width: blockWidth, height: 28), cornerRadius: 4)
            block.position = CGPoint(x: x + blockWidth / 2, y: baseY + 46)
            block.fillColor = SKColor(red: 0.16, green: 0.22, blue: 0.27, alpha: 1)
            block.strokeColor = SKColor(white: 1, alpha: 0.08)
            block.zPosition = 5
            worldLayer.addChild(block)
            x += blockWidth + 12
        }

        let lanes = arenaLaneCount()
        let laneWidth = size.width / CGFloat(lanes)
        laneWarningNodes.removeAll()
        for lane in 0..<lanes {
            let warning = SKShapeNode(rectOf: CGSize(width: laneWidth * 0.82, height: 158), cornerRadius: 6)
            warning.position = CGPoint(x: laneWidth * CGFloat(lane) + laneWidth / 2, y: wallTopY + 82)
            warning.fillColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 0.24)
            warning.strokeColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 0.26)
            warning.lineWidth = 1
            warning.glowWidth = 10
            warning.alpha = 0
            warning.zPosition = 6
            laneWarningNodes.append(warning)
            worldLayer.addChild(warning)
        }

        let relay = SKSpriteNode(imageNamed: "RelayTower")
        let relayHeight = min(size.height * 0.24, 216)
        relay.size = CGSize(width: relayHeight * 0.64, height: relayHeight)
        relay.position = CGPoint(x: size.width / 2, y: wallTopY + relayHeight * 0.34)
        relay.zPosition = 8
        worldLayer.addChild(relay)

        let barWidth = max(120, size.width - 44)
        let barBack = SKShapeNode(rectOf: CGSize(width: barWidth, height: 6), cornerRadius: 3)
        barBack.position = CGPoint(x: size.width / 2, y: wallTopY + 14)
        barBack.fillColor = SKColor(white: 1, alpha: 0.12)
        barBack.strokeColor = .clear
        barBack.zPosition = 30
        worldLayer.addChild(barBack)

        baseHealthFill = SKShapeNode(rectOf: CGSize(width: barWidth, height: 6), cornerRadius: 3)
        baseHealthFill.position = barBack.position
        baseHealthFill.fillColor = SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1)
        baseHealthFill.strokeColor = .clear
        baseHealthFill.zPosition = 31
        worldLayer.addChild(baseHealthFill)
    }

    func buildPlayer() {
        playerNode.removeFromParent()
        playerNode = SKNode()
        playerNode.position = CGPoint(x: size.width / 2, y: playerY)
        playerNode.zPosition = 35

        let shadow = SKShapeNode(ellipseOf: CGSize(width: 78, height: 20))
        shadow.fillColor = SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 0.16)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 0, y: -34)
        playerNode.addChild(shadow)

        let body = SKShapeNode(rectOf: CGSize(width: 44, height: 38), cornerRadius: 8)
        body.fillColor = SKColor(red: 0.13, green: 0.21, blue: 0.27, alpha: 1)
        body.strokeColor = SKColor(white: 1, alpha: 0.18)
        playerNode.addChild(body)

        let head = SKShapeNode(rectOf: CGSize(width: 30, height: 26), cornerRadius: 9)
        head.position = CGPoint(x: 0, y: 29)
        head.fillColor = SKColor(red: 0.90, green: 0.97, blue: 1, alpha: 1)
        head.strokeColor = .clear
        playerNode.addChild(head)

        let visor = SKShapeNode(rectOf: CGSize(width: 18, height: 6), cornerRadius: 3)
        visor.position = CGPoint(x: 0, y: 31)
        visor.fillColor = SKColor(red: 0.25, green: 0.84, blue: 1, alpha: 1)
        visor.strokeColor = .clear
        playerNode.addChild(visor)

        let barrel = SKShapeNode(rectOf: CGSize(width: 11, height: 48), cornerRadius: 4)
        barrel.position = CGPoint(x: 0, y: 58)
        barrel.fillColor = SKColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 1)
        barrel.strokeColor = .clear
        playerNode.addChild(barrel)

        let muzzle = SKShapeNode(rectOf: CGSize(width: 22, height: 10), cornerRadius: 3)
        muzzle.position = CGPoint(x: 0, y: 84)
        muzzle.fillColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1)
        muzzle.strokeColor = .clear
        playerNode.addChild(muzzle)

        let sprite = SKSpriteNode(imageNamed: "Commander")
        sprite.size = CGSize(width: 88, height: 118)
        sprite.position = CGPoint(x: 0, y: 18)
        sprite.zPosition = 3
        playerNode.addChild(sprite)

        worldLayer.addChild(playerNode)
    }

    func buildHUD() {
        let panel = SKShapeNode(rectOf: CGSize(width: size.width - 20, height: 84), cornerRadius: 8)
        panel.position = CGPoint(x: size.width / 2, y: size.height - 52)
        panel.fillColor = SKColor(red: 0.05, green: 0.07, blue: 0.10, alpha: 0.78)
        panel.strokeColor = SKColor(white: 1, alpha: 0.14)
        panel.zPosition = -1
        hudLayer.addChild(panel)

        let title = makeLabel("SIGNALFALL SURVIVOR", size: 13, weight: "AvenirNext-Heavy", color: SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1))
        title.horizontalAlignmentMode = .left
        title.position = CGPoint(x: 22, y: size.height - 28)
        hudLayer.addChild(title)

        timeLabel = makeLabel("00:00", size: 21, weight: "AvenirNext-Heavy", color: .white)
        timeLabel.horizontalAlignmentMode = .left
        timeLabel.position = CGPoint(x: 22, y: size.height - 62)
        hudLayer.addChild(timeLabel)

        waveLabel = makeLabel("Wave 1", size: 16, weight: "AvenirNext-Heavy", color: .white)
        waveLabel.horizontalAlignmentMode = .left
        waveLabel.position = CGPoint(x: min(132, size.width * 0.34), y: size.height - 61)
        hudLayer.addChild(waveLabel)

        chapterLabel = makeLabel("CH 1", size: 12, weight: "AvenirNext-DemiBold", color: SKColor(white: 0.74, alpha: 1))
        chapterLabel.horizontalAlignmentMode = .right
        chapterLabel.position = CGPoint(x: size.width - 126, y: size.height - 20)
        hudLayer.addChild(chapterLabel)

        scoreLabel = makeLabel("Score 0", size: 14, weight: "AvenirNext-DemiBold", color: SKColor(white: 0.86, alpha: 1))
        scoreLabel.horizontalAlignmentMode = .left
        scoreLabel.position = CGPoint(x: 22, y: size.height - 84)
        hudLayer.addChild(scoreLabel)

        baseLabel = makeLabel("Base 100%", size: 14, weight: "AvenirNext-DemiBold", color: SKColor(white: 0.86, alpha: 1))
        baseLabel.horizontalAlignmentMode = .left
        baseLabel.position = CGPoint(x: min(132, size.width * 0.34), y: size.height - 84)
        hudLayer.addChild(baseLabel)

        levelLabel = makeLabel("Lv 1", size: 15, weight: "AvenirNext-Heavy", color: SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1))
        levelLabel.horizontalAlignmentMode = .right
        levelLabel.position = CGPoint(x: size.width - 126, y: size.height - 36)
        hudLayer.addChild(levelLabel)

        moduleLabel = makeLabel("Core Rifle", size: 12, weight: "AvenirNext-DemiBold", color: SKColor(white: 0.82, alpha: 1))
        moduleLabel.horizontalAlignmentMode = .right
        moduleLabel.position = CGPoint(x: size.width - 126, y: size.height - 62)
        hudLayer.addChild(moduleLabel)

        let xpBarWidth = max(96, min(132, size.width * 0.28))
        xpProgressLabel = makeLabel("XP 0/\(xpNext)", size: 10, weight: "AvenirNext-DemiBold", color: SKColor(white: 0.78, alpha: 1))
        xpProgressLabel.horizontalAlignmentMode = .right
        xpProgressLabel.position = CGPoint(x: size.width - 126, y: size.height - 84)
        hudLayer.addChild(xpProgressLabel)

        xpProgressBack = SKShapeNode(rectOf: CGSize(width: xpBarWidth, height: 5), cornerRadius: 2.5)
        xpProgressBack.position = CGPoint(x: size.width - 126 - xpBarWidth / 2, y: size.height - 96)
        xpProgressBack.fillColor = SKColor(white: 1, alpha: 0.12)
        xpProgressBack.strokeColor = .clear
        hudLayer.addChild(xpProgressBack)

        xpProgressFill = SKShapeNode(rect: CGRect(x: -xpBarWidth / 2, y: -2.5, width: 0, height: 5), cornerRadius: 2.5)
        xpProgressFill.position = xpProgressBack.position
        xpProgressFill.fillColor = SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1)
        xpProgressFill.strokeColor = .clear
        hudLayer.addChild(xpProgressFill)

        let pause = makeButton(title: "II", name: "pause", size: CGSize(width: 42, height: 42), fill: SKColor(white: 1, alpha: 0.10))
        pause.position = CGPoint(x: size.width - 76, y: size.height - 52)
        hudLayer.addChild(pause)

        let restart = makeButton(title: "R", name: "restart", size: CGSize(width: 42, height: 42), fill: SKColor(white: 1, alpha: 0.10))
        restart.position = CGPoint(x: size.width - 30, y: size.height - 52)
        hudLayer.addChild(restart)

        #if DEBUG
        let speedButton = makeTestingSpeedButton()
        speedButton.position = CGPoint(x: size.width - 48, y: wallTopY + 22)
        hudLayer.addChild(speedButton)
        #endif

        let bossBarWidth = max(126, size.width - 44)
        bossMeterLabel = makeLabel("BOSS IN 00:00", size: 11, weight: "AvenirNext-DemiBold", color: SKColor(white: 0.78, alpha: 1))
        bossMeterLabel.horizontalAlignmentMode = .left
        bossMeterLabel.position = CGPoint(x: 22, y: size.height - 108)
        hudLayer.addChild(bossMeterLabel)

        bossMeterBack = SKShapeNode(rectOf: CGSize(width: bossBarWidth, height: 5), cornerRadius: 2.5)
        bossMeterBack.position = CGPoint(x: size.width / 2, y: size.height - 122)
        bossMeterBack.fillColor = SKColor(white: 1, alpha: 0.12)
        bossMeterBack.strokeColor = .clear
        hudLayer.addChild(bossMeterBack)

        bossMeterFill = SKShapeNode(rect: CGRect(x: -bossBarWidth / 2, y: -2.5, width: 0, height: 5), cornerRadius: 2.5)
        bossMeterFill.position = bossMeterBack.position
        bossMeterFill.fillColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1)
        bossMeterFill.strokeColor = .clear
        hudLayer.addChild(bossMeterFill)

        let pulseButton = makeOperatorPulseButton()
        pulseButton.position = CGPoint(x: size.width - 48, y: wallTopY + 82)
        hudLayer.addChild(pulseButton)

        let roundButton = makeLoadedRoundButton()
        roundButton.position = CGPoint(x: 48, y: wallTopY + 82)
        hudLayer.addChild(roundButton)
    }
}

private extension GameScene {
    func updatePlayer(delta: TimeInterval) {
        playerNode.position = CGPoint(x: size.width / 2, y: playerY)
        guard let focusX else { return }
        let guideX = clampedArenaX(focusX)
        focusReticle.position = CGPoint(x: guideX, y: max(wallTopY + 130, min(size.height - 138, focusReticle.position.y)))
    }

    func updateShooting(delta: TimeInterval) {
        fireTimer -= delta
        guard fireTimer <= 0 else { return }
        guard let target = nearestEnemyPosition(from: playerNode.position, range: 900) else { return }

        let stormLance = player.synthesis.contains(.stormLance)
        let interval = max(0.092, 0.42 / Double(player.fireRate))
        fireTimer = interval

        let muzzle = CGPoint(x: playerNode.position.x, y: playerNode.position.y + 88)
        var tags: Set<DamageTag> = [.kinetic]
        if player.frost > 0 { tags.insert(.frost) }
        if let extra = player.loadedRound.addedTag { tags.insert(extra) }
        if stormLance {
            tags.formUnion([.arc, .beam])
        }

        let shotDamage = player.damage * (stormLance ? 1.18 : 1)
        let shotPierce = player.pierce + (stormLance ? 1 : 0)
        let shotChain = player.chain + (stormLance ? 1 : 0)
        let shotColor = stormLance ? SKColor(red: 0.88, green: 0.96, blue: 1, alpha: 1) : .white
        shoot(from: muzzle, to: target, damage: shotDamage, color: shotColor, speed: 790, pierce: shotPierce, frost: player.frost, chain: shotChain, tags: tags)
        lastShootSoundAt = playThrottledSound("shoot.wav", lastPlayed: lastShootSoundAt, interval: 0.08)

        let spread = min(3, player.split)
        if spread > 0 {
            let baseAngle = angle(from: muzzle, to: target)
            for index in 1...spread {
                let offset = CGFloat(index) * 0.16
                shoot(from: CGPoint(x: muzzle.x - 9, y: muzzle.y - 6), angle: baseAngle - offset, damage: shotDamage * 0.62, color: SKColor(red: 0.45, green: 0.93, blue: 1, alpha: 1), speed: 720, pierce: shotPierce, frost: player.frost, chain: shotChain, tags: tags)
                shoot(from: CGPoint(x: muzzle.x + 9, y: muzzle.y - 6), angle: baseAngle + offset, damage: shotDamage * 0.62, color: SKColor(red: 0.45, green: 0.93, blue: 1, alpha: 1), speed: 720, pierce: shotPierce, frost: player.frost, chain: shotChain, tags: tags)
            }
        }

        spawnMuzzleParticles(at: muzzle)
    }

    func updateDrones(delta: TimeInterval) {
        let desired = min(player.synthesis.contains(.droneHive) ? 5 : 3, player.drones)
        while drones.count < desired {
            let node = buildDroneNode()
            worldLayer.addChild(node)
            drones.append(Drone(node: node, angle: CGFloat.random(in: 0...(.pi * 2)), fireTimer: Double.random(in: 0.1...0.6)))
        }
        while drones.count > desired {
            drones.removeLast().node.removeFromParent()
        }

        for index in drones.indices {
            drones[index].angle += CGFloat(delta) * (1.8 + CGFloat(index) * 0.35)
            let position = dronePosition(index: index, angle: drones[index].angle)
            drones[index].node.position = position
            drones[index].fireTimer -= delta

            guard drones[index].fireTimer <= 0,
                  let target = nearestEnemyPosition(from: position, range: 560) else {
                continue
            }

            drones[index].fireTimer = player.synthesis.contains(.droneHive) ? 0.42 : 0.58
            let tags: Set<DamageTag> = player.synthesis.contains(.droneHive) ? [.drone, .arc] : [.drone]
            shoot(from: position, to: target, damage: player.damage * 0.55, color: SKColor(red: 0.75, green: 0.66, blue: 1, alpha: 1), speed: 660, pierce: 0, frost: 0, chain: player.synthesis.contains(.droneHive) ? 1 : 0, tags: tags)
        }
    }

    func updateMortar(delta: TimeInterval) {
        guard player.mortar > 0 else { return }
        mortarTimer -= delta
        guard mortarTimer <= 0, let target = densestEnemyPosition() else { return }
        mortarTimer = max(0.95, 2.8 - Double(player.mortar) * 0.38)
        let glacial = player.synthesis.contains(.glacialArray)
        let radius = 56 + CGFloat(player.mortar) * 8 + (glacial ? 18 : 0)
        let frost = glacial ? max(player.frost, 0.7) : player.frost
        let color = glacial ? SKColor(red: 0.45, green: 0.85, blue: 1, alpha: 1) : SKColor(red: 1, green: 0.55, blue: 0.36, alpha: 1)
        var tags: Set<DamageTag> = [.explosive]
        if frost > 0 { tags.insert(.frost) }
        spawnBlast(at: target, radius: radius, damage: 28 + player.damage * 0.8, frost: frost, tags: tags, color: color)
    }

    func updateBeam(delta: TimeInterval) {
        guard player.beam > 0 else { return }
        beamTimer -= delta
        guard beamTimer <= 0 else { return }
        guard let target = nearestEnemyPosition(from: playerNode.position, range: 900) ?? densestEnemyPosition() else { return }

        beamTimer = max(1.05, 3.0 - Double(player.beam) * 0.32)
        spawnBeamStrike(atX: target.x)
    }

    func updateSynthesisPassives(delta: TimeInterval) {
        guard player.synthesis.contains(.bastionCircuit) else { return }
        baseHP = min(baseMaxHP, baseHP + CGFloat(delta) * 2.2)
    }

    func updateBullets(delta: TimeInterval) {
        let step = CGFloat(delta)
        for bulletIndex in stride(from: bullets.count - 1, through: 0, by: -1) {
            guard bullets.indices.contains(bulletIndex) else { continue }
            bullets[bulletIndex].life -= delta
            bullets[bulletIndex].node.position.x += bullets[bulletIndex].velocity.dx * step
            bullets[bulletIndex].node.position.y += bullets[bulletIndex].velocity.dy * step

            let position = bullets[bulletIndex].node.position
            var spent = bullets[bulletIndex].life <= 0 || position.x < -80 || position.x > size.width + 80 || position.y < -120 || position.y > size.height + 120

            for enemyIndex in enemies.indices {
                guard !spent, enemies.indices.contains(enemyIndex), bullets.indices.contains(bulletIndex) else { break }
                if bullets[bulletIndex].hitIDs.contains(enemies[enemyIndex].id) { continue }

                let distance = position.distance(to: enemies[enemyIndex].node.position)
                if distance <= enemies[enemyIndex].radius + bullets[bulletIndex].radius {
                    bullets[bulletIndex].hitIDs.insert(enemies[enemyIndex].id)
                    damageEnemy(at: enemyIndex, amount: bullets[bulletIndex].damage, frost: bullets[bulletIndex].frost, chain: bullets[bulletIndex].chain, tags: bullets[bulletIndex].tags)
                    bullets[bulletIndex].pierce -= 1
                    if bullets[bulletIndex].pierce < 0 {
                        spent = true
                    }
                }
            }

            if spent, bullets.indices.contains(bulletIndex) {
                bullets[bulletIndex].node.removeFromParent()
                bullets.remove(at: bulletIndex)
            }
        }
    }

    func updateEnemies(delta: TimeInterval) {
        let step = CGFloat(delta)
        for index in stride(from: enemies.count - 1, through: 0, by: -1) {
            guard enemies.indices.contains(index) else { continue }
            let node = enemies[index].node
            let slowFactor: CGFloat = enemies[index].slow > 0 ? 0.48 : 1
            enemies[index].slow = max(0, enemies[index].slow - delta)
            enemies[index].wobble += step * 4

            let centerPull = (size.width / 2 - node.position.x) / max(180, size.width * 0.55)
            let laneNoise = CGFloat(sin(Double(enemies[index].wobble))) * (enemies[index].traits.contains(.unstable) ? 0.45 : 0.12)
            let bias: CGFloat = enemies[index].traits.contains(.fast) ? 0.26 : 0.12
            node.position.x += (centerPull.clamped(to: -1...1) + laneNoise).clamped(to: -1...1) * enemies[index].speed * bias * step
            node.position.y -= enemies[index].speed * slowFactor * step
            node.setScale(1 + CGFloat(sin(Double(enemies[index].wobble))) * 0.035)

            if node.position.y - enemies[index].radius <= wallTopY {
                if enemies[index].id == bossEnemyID {
                    bossEnemyID = nil
                }
                breachBase(with: enemies[index])
                node.removeFromParent()
                enemies.remove(at: index)
                continue
            }

            if enemies[index].hp <= 0 {
                killEnemy(at: index)
                continue
            }

            updateHealthBar(for: index)
        }
    }

    func updateLaneWarnings() {
        guard !laneWarningNodes.isEmpty else { return }

        var threat = Array(repeating: CGFloat(0), count: laneWarningNodes.count)
        let warningDistance = GameBalance.laneThreatWarningDistance(chapter: currentStage.id)
        for enemy in enemies {
            let distanceToWall = enemy.node.position.y - enemy.radius - wallTopY
            let proximity = GameBalance.laneThreatIntensity(distanceToWall: distanceToWall, warningDistance: warningDistance)
            guard proximity > 0 else { continue }

            let lane = laneIndex(for: enemy.node.position.x, laneCount: laneWarningNodes.count)
            let severity: CGFloat
            if enemy.traits.contains(.boss) {
                severity = 1
            } else if enemy.traits.contains(.siege) {
                severity = 0.86
            } else if enemy.traits.contains(.fast) {
                severity = 0.72
            } else {
                severity = 0.58
            }
            threat[lane] = max(threat[lane], min(1, proximity * severity))
        }

        for index in laneWarningNodes.indices {
            let intensity = threat[index]
            let warning = laneWarningNodes[index]
            warning.alpha = intensity
            warning.xScale = 0.78 + intensity * 0.22
            warning.yScale = 0.82 + intensity * 0.18
            warning.fillColor = intensity > 0.72
                ? SKColor(red: 1, green: 0.24, blue: 0.32, alpha: 0.34)
                : SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 0.24)
            warning.strokeColor = intensity > 0.72
                ? SKColor(red: 1, green: 0.35, blue: 0.40, alpha: 0.52)
                : SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 0.26)
        }
    }

    func updatePickups(delta: TimeInterval) {
        let step = CGFloat(delta)
        for index in stride(from: pickups.count - 1, through: 0, by: -1) {
            guard pickups.indices.contains(index) else { continue }
            let node = pickups[index].node
            let target = CGPoint(x: playerNode.position.x, y: playerNode.position.y + 18)
            let distance = node.position.distance(to: target)
            let direction = CGVector(dx: (target.x - node.position.x) / max(1, distance), dy: (target.y - node.position.y) / max(1, distance))
            let acceleration = GameBalance.pickupAutoCollectAcceleration(distance: distance, magnet: player.signalMagnet)
            pickups[index].velocity.dx += direction.dx * acceleration * step
            pickups[index].velocity.dy += direction.dy * acceleration * step

            let speed = hypot(pickups[index].velocity.dx, pickups[index].velocity.dy)
            if speed > GameBalance.pickupAutoCollectMaxSpeed {
                let speedScale = GameBalance.pickupAutoCollectMaxSpeed / speed
                pickups[index].velocity.dx *= speedScale
                pickups[index].velocity.dy *= speedScale
            }

            node.position.x += pickups[index].velocity.dx * step
            node.position.y += pickups[index].velocity.dy * step
            pickups[index].velocity.dx *= 0.985
            pickups[index].velocity.dy *= 0.985
            pickups[index].life -= delta
            node.zRotation += step * 3

            if node.position.distance(to: target) < GameBalance.pickupCollectRadius {
                collectPickup(at: index)
                continue
            }

            if pickups[index].life <= 0 {
                collectPickup(at: index)
            }
        }
    }

    func collectPickup(at index: Int) {
        guard pickups.indices.contains(index) else { return }
        let pickup = pickups[index]
        lastPickupSoundAt = playThrottledSound("core_pickup.wav", lastPlayed: lastPickupSoundAt, interval: 0.05)
        gainXP(pickup.value)
        pickup.node.removeFromParent()
        pickups.remove(at: index)
    }

    func updateBlasts(delta: TimeInterval) {
        for index in stride(from: blasts.count - 1, through: 0, by: -1) {
            guard blasts.indices.contains(index) else { continue }
            if !blasts[index].applied {
                blasts[index].applied = true
                for enemyIndex in enemies.indices {
                    guard enemies.indices.contains(enemyIndex) else { continue }
                    let distance = enemies[enemyIndex].node.position.distance(to: blasts[index].node.position)
                    if distance <= blasts[index].radius + enemies[enemyIndex].radius {
                        let falloff = max(0.25, 1 - distance / (blasts[index].radius * 1.7))
                        damageEnemy(at: enemyIndex, amount: blasts[index].damage * falloff, frost: blasts[index].frost, chain: 0, tags: blasts[index].tags)
                    }
                }
            }

            blasts[index].life -= delta
            let progress = max(0, CGFloat(blasts[index].life / 0.32))
            blasts[index].node.alpha = progress
            blasts[index].node.setScale(1.1 - progress * 0.25)

            if blasts[index].life <= 0 {
                blasts[index].node.removeFromParent()
                blasts.remove(at: index)
            }
        }
    }

    func runSpawnDirector(delta: TimeInterval) {
        spawnTimer -= delta
        let pressure = GameBalance.spawnPressure(elapsed: elapsed, stage: currentStage)
        if spawnTimer <= 0, elapsed < currentStage.duration || !bossSpawned {
            spawnPack()
            spawnTimer = GameBalance.spawnInterval(wave: wave, pressure: pressure)
        }

        if !bossSpawned {
            updateBossWarning()
        }

        if !bossSpawned, bossTimer <= 0 {
            spawnBoss()
        }
    }

    func updateStageCompletion() {
        if currentStage.isEndless {
            if bossSpawned, bossDefeated {
                endlessBossWave += 1
                bossSpawned = false
                bossDefeated = false
                bossWarningShown = false
                bossEnemyID = nil
                bossWarningLaneX = nil
                bossWarningNode?.removeFromParent()
                bossWarningNode = nil
                bossTimer = currentStage.bossAppearsAt
            }
            return
        }
        guard bossSpawned, bossDefeated, elapsed >= currentStage.duration else { return }
        completeRun(victory: true)
    }
}

private extension GameScene {
    func spawnPack() {
        let bonus = selectedChapter > 1 && Double.random(in: 0...1) < 0.18 ? 1 : 0
        let lateChapterBonus = selectedChapter > 2 && wave > 5 ? 1 : 0
        let count = GameBalance.baselinePackSize(chapter: currentStage.id, wave: wave) + bonus + lateChapterBonus
        for _ in 0..<count {
            spawnEnemy(kind: weightedEnemyKind())
        }
    }

    func weightedEnemyKind() -> EnemyKind {
        let available = currentStage.enemyTable.filter { wave >= $0.earliestWave }
        let total = available.reduce(0) { $0 + max(0, $1.weight) }
        guard total > 0 else { return .walker }

        var roll = Double.random(in: 0..<total)
        for rule in available {
            roll -= rule.weight
            if roll <= 0 {
                return rule.kind
            }
        }
        return available.last?.kind ?? .walker
    }

    func updateBossWarning() {
        guard bossTimer <= GameBalance.bossWarningLeadTime(chapter: currentStage.id) else { return }
        guard !bossWarningShown else {
            let urgency = GameBalance.bossWarningUrgency(timer: bossTimer, chapter: currentStage.id)
            bossWarningNode?.alpha = 0.66 + urgency * 0.22
            return
        }

        bossWarningShown = true
        let laneX = bossWarningLaneX ?? randomBossLaneX()
        bossWarningLaneX = laneX
        showBossWarning(atX: laneX)
    }

    func randomBossLaneX() -> CGFloat {
        let lanes = arenaLaneCount()
        let lane = Int.random(in: 0..<lanes)
        let laneWidth = size.width / CGFloat(lanes)
        return clampedArenaX(laneWidth * CGFloat(lane) + laneWidth / 2)
    }

    func showBossWarning(atX x: CGFloat) {
        bossWarningNode?.removeFromParent()

        let marker = SKNode()
        marker.zPosition = 63
        marker.alpha = 0.66

        let beamWidth = min(92, max(62, size.width * 0.20))
        let beamHeight = size.height - wallTopY + 62
        let beam = SKShapeNode(rectOf: CGSize(width: beamWidth, height: beamHeight), cornerRadius: 8)
        beam.position = CGPoint(x: x, y: wallTopY + beamHeight / 2 - 34)
        beam.fillColor = SKColor(red: 1, green: 0.18, blue: 0.24, alpha: 0.09)
        beam.strokeColor = SKColor(red: 1, green: 0.35, blue: 0.40, alpha: 0.62)
        beam.lineWidth = 2
        beam.glowWidth = 16
        marker.addChild(beam)

        for index in 0..<4 {
            let tick = SKShapeNode(rectOf: CGSize(width: beamWidth * 0.72, height: 3), cornerRadius: 1.5)
            tick.position = CGPoint(x: x, y: wallTopY + 72 + CGFloat(index) * 68)
            tick.fillColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 0.54)
            tick.strokeColor = .clear
            tick.glowWidth = 8
            marker.addChild(tick)
        }

        let reticle = SKShapeNode(circleOfRadius: beamWidth * 0.40)
        reticle.position = CGPoint(x: x, y: min(size.height - 138, wallTopY + 326))
        reticle.fillColor = .clear
        reticle.strokeColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 0.9)
        reticle.lineWidth = 3
        reticle.glowWidth = 14
        marker.addChild(reticle)

        let laneLabel = makeLabel("BOSS BREACH", size: 13, weight: "AvenirNext-Heavy", color: SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1))
        laneLabel.position = CGPoint(x: max(76, min(size.width - 76, x)), y: reticle.position.y + 48)
        marker.addChild(laneLabel)

        beam.run(.repeatForever(.sequence([.fadeAlpha(to: 0.34, duration: 0.28), .fadeAlpha(to: 0.82, duration: 0.28)])))
        reticle.run(.repeatForever(.sequence([.scale(to: 1.18, duration: 0.32), .scale(to: 0.92, duration: 0.28)])))
        marker.run(.sequence([.wait(forDuration: 0.02), .fadeAlpha(to: 0.82, duration: 0.20)]))

        worldLayer.addChild(marker)
        bossWarningNode = marker
        playSound("boss_warning.wav")
        addFloatingText(currentStage.bossRule.uppercased(), at: CGPoint(x: size.width / 2, y: size.height - 162), color: SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1))
    }

    func spawnBoss() {
        bossSpawned = true
        bossTimer = .infinity
        let laneX = bossWarningLaneX
        bossWarningNode?.removeFromParent()
        bossWarningNode = nil
        bossWarningLaneX = nil
        bossEnemyID = spawnEnemy(kind: .boss, forcedX: laneX)
        playSound("boss_spawn.wav")
        addFloatingText(currentStage.bossName.uppercased(), at: CGPoint(x: size.width / 2, y: size.height - 130), color: SKColor(red: 1, green: 0.35, blue: 0.40, alpha: 1))
        addFloatingText(currentStage.bossRule.uppercased(), at: CGPoint(x: size.width / 2, y: size.height - 160), color: SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1))
    }

    @discardableResult
    func spawnEnemy(kind: EnemyKind, forcedX: CGFloat? = nil) -> Int {
        nextEnemyID += 1
        let difficulty = GameBalance.enemyDifficulty(elapsed: elapsed, wave: wave, chapter: currentStage.id)
        let stats = enemyStats(kind: kind)
        let radius = stats.radius

        let body = SKShapeNode(circleOfRadius: radius)
        body.fillColor = kind.color.withAlphaComponent(0.20)
        body.strokeColor = kind.color.withAlphaComponent(0.44)
        body.lineWidth = 2
        body.glowWidth = kind == .boss ? 12 : 5
        let laneX: CGFloat
        if let forcedX {
            laneX = forcedX
        } else {
            let lanes = arenaLaneCount()
            let lane = Int.random(in: 0..<lanes)
            let laneWidth = size.width / CGFloat(lanes)
            laneX = laneWidth * CGFloat(lane) + laneWidth / 2 + CGFloat.random(in: -min(20, laneWidth * 0.22)...min(20, laneWidth * 0.22))
        }
        body.position = CGPoint(x: clampedArenaX(laneX), y: size.height + CGFloat.random(in: 30...110))
        body.zPosition = 24

        let sprite = SKSpriteNode(imageNamed: kind.textureName)
        let spriteScale: CGFloat = kind == .boss ? 2.45 : 2.85
        sprite.size = CGSize(width: radius * spriteScale, height: radius * spriteScale)
        sprite.zPosition = 2
        body.addChild(sprite)

        if kind != .boss {
            let leftEye = SKShapeNode(circleOfRadius: max(2, radius * 0.14))
            leftEye.position = CGPoint(x: -radius * 0.34, y: radius * 0.16)
            leftEye.fillColor = SKColor(white: 0, alpha: 0.70)
            leftEye.strokeColor = .clear
            leftEye.zPosition = 3
            body.addChild(leftEye)

            let rightEye = SKShapeNode(circleOfRadius: max(2, radius * 0.14))
            rightEye.position = CGPoint(x: radius * 0.34, y: radius * 0.16)
            rightEye.fillColor = SKColor(white: 0, alpha: 0.70)
            rightEye.strokeColor = .clear
            rightEye.zPosition = 3
            body.addChild(rightEye)
        }

        let healthBack = SKShapeNode(rect: CGRect(x: -radius, y: radius + 8, width: radius * 2, height: 4))
        healthBack.fillColor = SKColor(white: 0, alpha: 0.45)
        healthBack.strokeColor = .clear
        healthBack.zPosition = 4
        body.addChild(healthBack)

        let healthFill = SKShapeNode(rect: CGRect(x: -radius, y: radius + 8, width: radius * 2, height: 4))
        healthFill.fillColor = kind == .boss ? SKColor(red: 1, green: 0.35, blue: 0.40, alpha: 1) : SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1)
        healthFill.strokeColor = .clear
        healthFill.zPosition = 5
        body.addChild(healthFill)

        if kind == .boss {
            addBossTell(to: body, radius: radius)
        }

        worldLayer.addChild(body)

        let endlessBossMultiplier: CGFloat = (kind == .boss && currentStage.isEndless)
            ? 1 + GameBalance.endlessBossHPGrowth * CGFloat(endlessBossWave)
            : 1
        let scaledHP = stats.hp * difficulty * endlessBossMultiplier
        enemies.append(
            Enemy(
                id: nextEnemyID,
                node: body,
                healthFill: healthFill,
                kind: kind,
                hp: scaledHP,
                maxHP: scaledHP,
                speed: stats.speed * (1 + CGFloat(wave) * 0.018),
                damage: stats.damage,
                radius: radius,
                xp: stats.xp,
                traits: kind.traits
            )
        )
        return nextEnemyID
    }

    func addBossTell(to body: SKShapeNode, radius: CGFloat) {
        switch currentStage.id {
        case 1:
            let scales: [CGFloat] = [1.24, 1.58, 1.92]
            for (index, scale) in scales.enumerated() {
                let ring = SKShapeNode(circleOfRadius: radius * scale)
                ring.fillColor = .clear
                ring.strokeColor = SKColor(red: 0.88, green: 0.96, blue: 1, alpha: 0.48)
                ring.lineWidth = 2
                ring.glowWidth = 8
                ring.zPosition = 1
                ring.alpha = 0.36
                body.addChild(ring)
                ring.run(.repeatForever(.sequence([
                    .wait(forDuration: Double(index) * 0.14),
                    .fadeAlpha(to: 0.76, duration: 0.22),
                    .fadeAlpha(to: 0.22, duration: 0.34)
                ])))
            }
        case 2:
            for side in [-1, 1] {
                let flare = SKShapeNode(rectOf: CGSize(width: 8, height: radius * 1.45), cornerRadius: 4)
                flare.position = CGPoint(x: CGFloat(side) * (radius + 12), y: -4)
                flare.fillColor = SKColor(red: 1, green: 0.35, blue: 0.16, alpha: 0.82)
                flare.strokeColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 0.84)
                flare.lineWidth = 2
                flare.glowWidth = 14
                flare.zPosition = 1
                body.addChild(flare)
                flare.run(.repeatForever(.sequence([
                    .scaleY(to: 1.18, duration: 0.22),
                    .scaleY(to: 0.84, duration: 0.20)
                ])))
            }
        default:
            let halo = SKShapeNode(circleOfRadius: radius * 1.34)
            halo.fillColor = SKColor(red: 0.82, green: 0.96, blue: 1, alpha: 0.10)
            halo.strokeColor = SKColor(red: 0.88, green: 0.96, blue: 1, alpha: 0.74)
            halo.lineWidth = 3
            halo.glowWidth = 16
            halo.zPosition = 1
            body.addChild(halo)

            let antenna = SKShapeNode(rectOf: CGSize(width: 6, height: radius * 1.62), cornerRadius: 3)
            antenna.position = CGPoint(x: 0, y: radius * 0.58)
            antenna.fillColor = SKColor(red: 0.88, green: 0.96, blue: 1, alpha: 0.82)
            antenna.strokeColor = .clear
            antenna.glowWidth = 12
            antenna.zPosition = 1
            body.addChild(antenna)

            halo.run(.repeatForever(.sequence([
                .fadeAlpha(to: 0.42, duration: 0.30),
                .fadeAlpha(to: 0.92, duration: 0.30)
            ])))
        }
    }

    func enemyStats(kind: EnemyKind) -> (hp: CGFloat, speed: CGFloat, radius: CGFloat, damage: CGFloat, xp: Int) {
        switch kind {
        case .walker: return (34, 50, 16, 3.5, 2)
        case .skitter: return (24, 88, 13, 3, 2)
        case .brute: return (94, 35, 24, 9, 5)
        case .bulwark: return (124, 29, 25, 12, 7)
        case .wisp: return (60, 70, 18, 8, 6)
        case .boss: return (520 + CGFloat(currentStage.id - 1) * 190, 23, 42, 21 + CGFloat(currentStage.id) * 3, 28 + currentStage.id * 4)
        }
    }

    func shoot(from start: CGPoint, to target: CGPoint, damage: CGFloat, color: SKColor, speed: CGFloat, pierce: Int, frost: CGFloat, chain: Int, tags: Set<DamageTag>) {
        shoot(from: start, angle: angle(from: start, to: target), damage: damage, color: color, speed: speed, pierce: pierce, frost: frost, chain: chain, tags: tags)
    }

    func shoot(from start: CGPoint, angle: CGFloat, damage: CGFloat, color: SKColor, speed: CGFloat, pierce: Int, frost: CGFloat, chain: Int, tags: Set<DamageTag>) {
        let radius: CGFloat = 4
        let node = SKShapeNode(circleOfRadius: radius)
        node.position = start
        node.fillColor = color
        node.strokeColor = .clear
        node.glowWidth = 8
        node.zPosition = 45
        worldLayer.addChild(node)

        let velocity = CGVector(
            dx: CGFloat(cos(Double(angle))) * speed,
            dy: CGFloat(sin(Double(angle))) * speed
        )
        bullets.append(Bullet(node: node, velocity: velocity, damage: damage, radius: radius, pierce: pierce, frost: frost, chain: chain, tags: tags, life: 1.35))
    }

    func spawnBlast(at point: CGPoint, radius: CGFloat, damage: CGFloat, frost: CGFloat = 0, tags: Set<DamageTag> = [.explosive], color: SKColor) {
        let node = SKShapeNode(circleOfRadius: radius)
        node.position = point
        node.fillColor = color.withAlphaComponent(0.18)
        node.strokeColor = color
        node.lineWidth = 4
        node.glowWidth = 16
        node.zPosition = 50
        worldLayer.addChild(node)
        blasts.append(Blast(node: node, radius: radius, damage: damage, frost: frost, tags: tags, life: 0.32, applied: false))
    }

    func spawnBeamStrike(atX x: CGFloat) {
        let beamWidth = CGFloat(16 + player.beam * 5)
        let height = size.height - wallTopY + 80
        let node = SKShapeNode(rectOf: CGSize(width: beamWidth, height: height), cornerRadius: beamWidth / 2)
        node.position = CGPoint(x: clampedArenaX(x), y: wallTopY + height / 2 - 20)
        node.fillColor = SKColor(red: 0.88, green: 0.96, blue: 1, alpha: 0.18)
        node.strokeColor = SKColor(red: 0.88, green: 0.96, blue: 1, alpha: 0.9)
        node.lineWidth = 2
        node.glowWidth = 18
        node.zPosition = 46
        worldLayer.addChild(node)
        node.run(.sequence([.fadeOut(withDuration: 0.22), .removeFromParent()]))

        let damage = player.damage * (1.2 + CGFloat(player.beam) * 0.28)
        var tags: Set<DamageTag> = [.beam]
        if player.synthesis.contains(.dawnPrism) {
            tags.insert(.frost)
        }
        for enemyIndex in enemies.indices {
            guard enemies.indices.contains(enemyIndex) else { continue }
            let distance = abs(enemies[enemyIndex].node.position.x - node.position.x)
            if distance <= beamWidth / 2 + enemies[enemyIndex].radius {
                damageEnemy(at: enemyIndex, amount: damage, frost: player.synthesis.contains(.dawnPrism) ? 0.35 : 0, chain: 0, tags: tags)
            }
        }
    }

    func spawnMuzzleParticles(at point: CGPoint) {
        for _ in 0..<5 {
            spawnParticle(
                at: point,
                velocity: CGVector(dx: CGFloat.random(in: -70...70), dy: CGFloat.random(in: 80...190)),
                color: .white,
                size: CGFloat.random(in: 2...4),
                life: Double.random(in: 0.08...0.18)
            )
        }
    }

    func spawnParticle(at point: CGPoint, velocity: CGVector, color: SKColor, size: CGFloat, life: TimeInterval) {
        let node = SKShapeNode(circleOfRadius: size)
        node.position = point
        node.fillColor = color
        node.strokeColor = .clear
        node.zPosition = 70
        worldLayer.addChild(node)
        particles.append(Particle(node: node, velocity: velocity, life: life, maxLife: life))
    }

    func addFloatingText(_ text: String, at point: CGPoint, color: SKColor = .white) {
        let label = makeLabel(text, size: 16, weight: "AvenirNext-Heavy", color: color)
        label.position = point
        label.zPosition = 80
        worldLayer.addChild(label)
        floaters.append(FloatingText(node: label, life: 0.8))
    }

    func spawnPickup(at point: CGPoint, value: Int, rare: Bool = false) {
        let diamond: CGFloat = rare ? 15 : 11
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: diamond))
        path.addLine(to: CGPoint(x: diamond, y: 0))
        path.addLine(to: CGPoint(x: 0, y: -diamond))
        path.addLine(to: CGPoint(x: -diamond, y: 0))
        path.closeSubpath()

        let node = SKShapeNode(path: path)
        node.position = point
        if rare {
            node.fillColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 0.32)
            node.strokeColor = SKColor(red: 1, green: 0.86, blue: 0.45, alpha: 1)
            node.glowWidth = 16
        } else {
            node.fillColor = SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 0.22)
            node.strokeColor = SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 0.88)
            node.glowWidth = 8
        }
        node.zPosition = 28

        let sprite = SKSpriteNode(imageNamed: "SignalCore")
        sprite.size = rare ? CGSize(width: 46, height: 46) : CGSize(width: 34, height: 34)
        sprite.zPosition = 2
        if rare {
            sprite.color = SKColor(red: 1, green: 0.86, blue: 0.45, alpha: 1)
            sprite.colorBlendFactor = 0.55
            sprite.run(.repeatForever(.rotate(byAngle: .pi * 2, duration: 2.4)))
        }
        node.addChild(sprite)

        worldLayer.addChild(node)

        pickups.append(
            Pickup(
                node: node,
                velocity: CGVector(dx: CGFloat.random(in: -35...35), dy: CGFloat.random(in: -10...55)),
                value: value,
                life: 8,
                isRare: rare
            )
        )
    }

    func buildDroneNode() -> SKNode {
        let node = SKNode()
        node.zPosition = 42

        let body = SKShapeNode(rectOf: CGSize(width: 26, height: 18), cornerRadius: 6)
        body.fillColor = SKColor(red: 0.18, green: 0.14, blue: 0.29, alpha: 1)
        body.strokeColor = SKColor(red: 0.62, green: 0.52, blue: 1, alpha: 1)
        body.glowWidth = 8
        node.addChild(body)

        let wing = SKShapeNode(rectOf: CGSize(width: 9, height: 30), cornerRadius: 3)
        wing.fillColor = SKColor(red: 0.75, green: 0.66, blue: 1, alpha: 1)
        wing.strokeColor = .clear
        node.addChild(wing)
        return node
    }
}

private extension GameScene {
    func damageEnemy(at index: Int, amount: CGFloat, frost: CGFloat, chain: Int, tags: Set<DamageTag>) {
        guard enemies.indices.contains(index) else { return }
        let multiplier = GameBalance.damageMultiplier(for: enemies[index].kind, tags: tags)
        let finalDamage = amount * multiplier
        enemies[index].hp -= finalDamage
        lastHitSoundAt = playThrottledSound("enemy_hit.wav", lastPlayed: lastHitSoundAt, interval: 0.07)
        if frost > 0 {
            enemies[index].slow = max(enemies[index].slow, TimeInterval(0.45 + frost))
        }

        let enemyID = enemies[index].id
        if let feedback = GameBalance.counterFeedback(for: enemies[index].kind, tags: tags),
           elapsed >= counterFeedbackCooldowns[enemyID, default: -10] {
            let color = feedback.isPositive
                ? SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1)
                : SKColor(red: 1, green: 0.35, blue: 0.40, alpha: 1)
            addFloatingText(feedback.text, at: CGPoint(x: enemies[index].node.position.x, y: enemies[index].node.position.y + enemies[index].radius + 14), color: color)
            counterFeedbackCooldowns[enemyID] = elapsed + 0.9
        }

        guard chain > 0, Double.random(in: 0...1) < min(0.18 + Double(chain) * 0.08, 0.46) else { return }
        let sourcePoint = enemies[index].node.position
        var bestIndex: Int?
        var bestDistance: CGFloat = 150
        for candidateIndex in enemies.indices where candidateIndex != index {
            let distance = enemies[candidateIndex].node.position.distance(to: sourcePoint)
            if distance < bestDistance {
                bestDistance = distance
                bestIndex = candidateIndex
            }
        }

        if let bestIndex {
            let chainTags: Set<DamageTag> = [.arc]
            let chainMultiplier = GameBalance.damageMultiplier(for: enemies[bestIndex].kind, tags: chainTags)
            enemies[bestIndex].hp -= amount * (0.28 + CGFloat(chain) * 0.05) * chainMultiplier
            spawnChain(from: sourcePoint, to: enemies[bestIndex].node.position)
        }
    }

    func spawnChain(from start: CGPoint, to end: CGPoint) {
        let path = CGMutablePath()
        path.move(to: start)
        let mid = CGPoint(x: (start.x + end.x) / 2 + CGFloat.random(in: -14...14), y: (start.y + end.y) / 2 + CGFloat.random(in: -14...14))
        path.addLine(to: mid)
        path.addLine(to: end)
        let node = SKShapeNode(path: path)
        node.strokeColor = SKColor(red: 1, green: 0.88, blue: 0.36, alpha: 1)
        node.lineWidth = 3
        node.glowWidth = 14
        node.zPosition = 72
        worldLayer.addChild(node)
        chains.append(ChainBolt(node: node, life: 0.13))
    }

    func killEnemy(at index: Int) {
        guard enemies.indices.contains(index) else { return }
        let enemy = enemies[index]
        score += Int(enemy.maxHP + CGFloat(enemy.xp * 12))
        if enemy.kind == .boss {
            bossDefeated = true
            bossEnemyID = nil
            addFloatingText("BOSS DOWN", at: CGPoint(x: size.width / 2, y: size.height - 154), color: SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1))
            playSound("boss_down.wav")
        } else {
            lastDownSoundAt = playThrottledSound("enemy_down.wav", lastPlayed: lastDownSoundAt, interval: 0.08)
        }
        let isRareDrop = enemy.kind != .boss && GameBalance.isRareSignalCoreRoll(Double.random(in: 0...1))
        let pickupValue = isRareDrop ? enemy.xp * GameBalance.rareSignalCoreXPMultiplier : enemy.xp
        spawnPickup(at: enemy.node.position, value: pickupValue, rare: isRareDrop)
        let killText = isRareDrop ? "+\(pickupValue) GOLD" : "+\(enemy.xp)"
        let killColor = isRareDrop ? SKColor(red: 1, green: 0.86, blue: 0.45, alpha: 1) : SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1)
        addFloatingText(killText, at: CGPoint(x: enemy.node.position.x, y: enemy.node.position.y + enemy.radius + 8), color: killColor)

        for _ in 0..<10 {
            spawnParticle(
                at: enemy.node.position,
                velocity: CGVector(dx: CGFloat.random(in: -140...140), dy: CGFloat.random(in: -40...170)),
                color: enemy.kind.color,
                size: CGFloat.random(in: 2...5),
                life: Double.random(in: 0.25...0.65)
            )
        }

        enemy.node.removeFromParent()
        counterFeedbackCooldowns[enemy.id] = nil
        enemies.remove(at: index)
    }

    func breachBase(with enemy: Enemy) {
        let reducedDamage = GameBalance.reducedBaseDamage(rawDamage: enemy.damage, armor: baseArmor)
        baseHP = max(0, baseHP - reducedDamage)
        lastBreachSoundAt = playThrottledSound("breach.wav", lastPlayed: lastBreachSoundAt, interval: 0.16)
        spawnBlast(at: CGPoint(x: enemy.node.position.x, y: wallTopY), radius: enemy.radius * 1.15, damage: 0, tags: [], color: SKColor(red: 1, green: 0.35, blue: 0.40, alpha: 1))
        addFloatingText("-\(Int(reducedDamage.rounded()))", at: CGPoint(x: enemy.node.position.x, y: wallTopY + 34), color: SKColor(red: 1, green: 0.35, blue: 0.40, alpha: 1))

        if relayFailsafeAvailable, baseHP <= GameBalance.relayFailsafeThreshold(maxHP: baseMaxHP) {
            triggerRelayFailsafe()
        }

        if baseHP <= 0 {
            completeRun(victory: false)
        }
    }

    func triggerRelayFailsafe() {
        relayFailsafeAvailable = false

        let repair = GameBalance.relayFailsafeRepair(maxHP: baseMaxHP, chapter: currentStage.id)
        baseHP = min(baseMaxHP, baseHP + repair)
        operatorPulseTimer = min(operatorPulseTimer, GameBalance.relayFailsafePulseCooldownCap())

        let slowDuration = GameBalance.relayFailsafeSlowDuration(chapter: currentStage.id)
        for index in enemies.indices {
            if enemies[index].node.position.y <= wallTopY + 240 {
                enemies[index].slow = max(enemies[index].slow, slowDuration)
            }
        }

        spawnBlast(
            at: CGPoint(x: size.width / 2, y: wallTopY + 90),
            radius: GameBalance.relayFailsafeRadius(chapter: currentStage.id),
            damage: GameBalance.relayFailsafeDamage(chapter: currentStage.id),
            frost: 0.9,
            tags: [.arc, .frost],
            color: SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1)
        )
        addFloatingText("RELAY FAILSAFE", at: CGPoint(x: size.width / 2, y: wallTopY + 166), color: SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1))
        addFloatingText("+\(Int(repair.rounded())) WALL", at: CGPoint(x: size.width / 2, y: wallTopY + 132), color: SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1))
        playSound("level_up.wav")
        updateHUD()
    }

    func cycleLoadedRound() {
        guard running, !pausedByUser, !upgradeOpen, !gameOver, !victory else { return }
        guard player.loadedRoundCooldown <= 0 else { return }
        player.loadedRound = player.loadedRound.next()
        player.loadedRoundCooldown = GameBalance.loadedRoundCooldown
        addFloatingText(player.loadedRound.label + " ROUND", at: CGPoint(x: 48, y: wallTopY + 122), color: player.loadedRound.color)
        updateHUD()
    }

    func triggerOperatorPulse() {
        guard running, !pausedByUser, !upgradeOpen, !gameOver, !victory, operatorPulseTimer <= 0 else { return }

        let rank = save.operatorRank
        operatorPulseTimer = GameBalance.operatorPulseCooldown(rank: rank)
        let repair = GameBalance.operatorPulseRepair(rank: rank)
        let damage = GameBalance.operatorPulseDamage(rank: rank)
        baseHP = min(baseMaxHP, baseHP + repair)

        let x = focusX ?? size.width / 2
        let point = CGPoint(x: clampedArenaX(x), y: wallTopY + 168)
        spawnBlast(
            at: point,
            radius: 116 + CGFloat(rank) * 5,
            damage: damage,
            frost: 0.85,
            tags: [.arc, .beam, .frost],
            color: SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1)
        )
        addFloatingText("OPERATOR PULSE", at: CGPoint(x: size.width / 2, y: wallTopY + 146), color: SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1))
        addFloatingText("+\(Int(repair)) WALL", at: CGPoint(x: size.width / 2, y: wallTopY + 112), color: SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1))
        playSound("level_up.wav")
        updateHUD()
    }

    func gainXP(_ amount: Int) {
        xp += amount
        while xp >= xpNext {
            xp -= xpNext
            level += 1
            xpNext = GameBalance.nextXPRequirement(after: xpNext)
            pendingUpgrades += 1
        }

        if pendingUpgrades > 0, !upgradeOpen {
            openUpgradePanel()
        }
    }

    func openUpgradePanel() {
        upgradeOpen = true
        currentUpgradeChoices = upgradeChoices()
        overlayLayer.removeAllChildren()
        playSound("level_up.wav")

        let dim = SKShapeNode(rect: CGRect(origin: .zero, size: size))
        dim.fillColor = SKColor(white: 0, alpha: 0.52)
        dim.strokeColor = .clear
        dim.name = "dim"
        overlayLayer.addChild(dim)

        let panelWidth = min(size.width - 28, 374)
        let panelHeight: CGFloat = 344
        let panel = SKShapeNode(rectOf: CGSize(width: panelWidth, height: panelHeight), cornerRadius: 8)
        panel.position = CGPoint(x: size.width / 2, y: size.height / 2)
        panel.fillColor = SKColor(red: 0.07, green: 0.10, blue: 0.14, alpha: 0.96)
        panel.strokeColor = SKColor(white: 1, alpha: 0.16)
        overlayLayer.addChild(panel)

        let kicker = makeLabel("LEVEL UP", size: 13, weight: "AvenirNext-Heavy", color: SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1))
        kicker.position = CGPoint(x: size.width / 2, y: size.height / 2 + 134)
        overlayLayer.addChild(kicker)

        let heading = makeLabel("Choose one module", size: 24, weight: "AvenirNext-Heavy", color: .white)
        heading.position = CGPoint(x: size.width / 2, y: size.height / 2 + 104)
        overlayLayer.addChild(heading)

        for (index, upgrade) in currentUpgradeChoices.enumerated() {
            let card = makeUpgradeCard(upgrade, index: index, width: panelWidth - 32)
            card.position = CGPoint(x: size.width / 2, y: size.height / 2 + 38 - CGFloat(index) * 84)
            overlayLayer.addChild(card)
        }
    }

    func upgradeChoices() -> [UpgradeKind] {
        var pool = UpgradeKind.allCases.filter { player.level(of: $0) < $0.maxLevel }
        if pool.count < 3 {
            pool = UpgradeKind.allCases
        }

        let synthesisNeeds = SynthesisKind.allCases
            .filter { !player.synthesis.contains($0) }
            .flatMap(\.requirements)
            .filter { player.level(of: $0.upgrade) < $0.level }
            .map(\.upgrade)

        var weighted = pool
        weighted.append(contentsOf: synthesisNeeds)

        if let dominant = GameBalance.dominantArchetype(levels: player.upgradeLevels) {
            let aligned = pool.filter { $0.archetype == dominant || $0.archetype == .shared }
            for _ in 0..<GameBalance.archetypeBiasWeight {
                weighted.append(contentsOf: aligned)
            }
        }

        var picked: [UpgradeKind] = []
        for upgrade in weighted.shuffled() where !picked.contains(upgrade) {
            picked.append(upgrade)
            if picked.count >= 3 { break }
        }
        return picked
    }

    func applyUpgrade(_ upgrade: UpgradeKind) {
        player.recordUpgrade(upgrade)
        switch upgrade {
        case .rapidCore:
            player.fireRate += 0.16
        case .hardSlugs:
            player.damage += 6
        case .splitBarrel:
            player.split += 1
        case .railTips:
            player.pierce += 1
        case .cryoRounds:
            player.frost += 0.16
        case .sentryDrone:
            player.drones += 1
        case .arcMortar:
            player.mortar += 1
        case .chainSpark:
            player.chain += 1
        case .phaseBeam:
            player.beam += 1
        case .plateWall:
            baseHP = min(baseMaxHP, baseHP + 18)
            baseArmor += 0.04
        }
        unlockAvailableSynthesis()
    }

    func unlockAvailableSynthesis() {
        let unlocked = SynthesisKind.unlocked(by: player.upgradeLevels)
        for synthesis in unlocked where !player.synthesis.contains(synthesis) {
            player.synthesis.insert(synthesis)
            applySynthesisBonus(synthesis)
            addFloatingText(synthesis.title.uppercased(), at: CGPoint(x: size.width / 2, y: playerY + 132), color: synthesisColor(synthesis))
            playSound("level_up.wav")
        }
    }

    func applySynthesisBonus(_ synthesis: SynthesisKind) {
        switch synthesis {
        case .stormLance:
            player.damage += 10
            player.pierce += 1
            player.chain += 1
        case .glacialArray:
            player.frost += 0.28
            player.mortar += 1
        case .droneHive:
            player.drones += 1
            player.fireRate += 0.18
        case .bastionCircuit:
            baseMaxHP += 28
            baseHP = min(baseMaxHP, baseHP + 28)
            baseArmor += 0.08
        case .dawnPrism:
            player.beam += 1
            player.damage += 6
        }
    }
}

private extension GameScene {
    func updateRain(delta: TimeInterval) {
        let step = CGFloat(delta)
        for index in rainDrops.indices {
            let rain = rainDrops[index].node
            rain.position.x += 120 * step
            rain.position.y -= rainDrops[index].speed * step
            if rain.position.y < -80 {
                rain.position.y = size.height + CGFloat.random(in: 10...120)
                rain.position.x = CGFloat.random(in: -80...size.width + 80)
            }
            if rain.position.x > size.width + 120 {
                rain.position.x = CGFloat.random(in: -140 ... -20)
            }
        }
    }

    func updateParticles(delta: TimeInterval) {
        let step = CGFloat(delta)
        for index in stride(from: particles.count - 1, through: 0, by: -1) {
            guard particles.indices.contains(index) else { continue }
            particles[index].life -= delta
            particles[index].velocity.dy -= 160 * step
            particles[index].node.position.x += particles[index].velocity.dx * step
            particles[index].node.position.y += particles[index].velocity.dy * step
            particles[index].node.alpha = max(0, CGFloat(particles[index].life / particles[index].maxLife))

            if particles[index].life <= 0 {
                particles[index].node.removeFromParent()
                particles.remove(at: index)
            }
        }
    }

    func updateFloaters(delta: TimeInterval) {
        for index in stride(from: floaters.count - 1, through: 0, by: -1) {
            guard floaters.indices.contains(index) else { continue }
            floaters[index].life -= delta
            floaters[index].node.position.y += CGFloat(delta) * 36
            floaters[index].node.alpha = max(0, CGFloat(floaters[index].life / 0.8))

            if floaters[index].life <= 0 {
                floaters[index].node.removeFromParent()
                floaters.remove(at: index)
            }
        }
    }

    func updateChains(delta: TimeInterval) {
        for index in stride(from: chains.count - 1, through: 0, by: -1) {
            guard chains.indices.contains(index) else { continue }
            chains[index].life -= delta
            chains[index].node.alpha = max(0, CGFloat(chains[index].life / 0.13))
            if chains[index].life <= 0 {
                chains[index].node.removeFromParent()
                chains.remove(at: index)
            }
        }
    }

    func updateHealthBar(for index: Int) {
        guard enemies.indices.contains(index) else { return }
        let enemy = enemies[index]
        let pct = max(0, min(1, enemy.hp / enemy.maxHP))
        let width = enemy.radius * 2
        enemy.healthFill.path = CGPath(rect: CGRect(x: -enemy.radius, y: enemy.radius + 8, width: width * pct, height: 4), transform: nil)
    }

    func updateHUD() {
        if currentStage.isEndless {
            timeLabel.text = formatTime(elapsed)
        } else {
            let remaining = max(0, currentStage.duration - elapsed)
            timeLabel.text = formatTime(remaining)
        }
        waveLabel.text = "Wave \(wave)"
        scoreLabel.text = "Score \(score)"
        baseLabel.text = "Wall \(Int(ceil(baseHP)))/\(Int(baseMaxHP))"
        levelLabel.text = "Lv \(level)"
        moduleLabel.text = moduleSummary()
        chapterLabel.text = "CH \(currentStage.id)"

        let barWidth = max(120, size.width - 44)
        let pct = max(0, min(1, baseHP / baseMaxHP))
        baseHealthFill.path = CGPath(rect: CGRect(x: -barWidth / 2, y: -3, width: barWidth * pct, height: 6), transform: nil)

        if pct < 0.35 {
            baseHealthFill.fillColor = SKColor(red: 1, green: 0.35, blue: 0.40, alpha: 1)
        } else if pct < 0.65 {
            baseHealthFill.fillColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1)
        } else {
            baseHealthFill.fillColor = SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1)
        }

        let xpBarWidth = max(96, min(132, size.width * 0.28))
        let xpReady = pendingUpgrades > 0
        let xpPct = xpReady ? 1 : GameBalance.xpProgressFraction(currentXP: xp, nextRequirement: xpNext)
        xpProgressLabel.text = xpReady ? "UPGRADE READY" : "XP \(xp)/\(xpNext)"
        xpProgressLabel.fontColor = xpReady ? SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1) : SKColor(white: 0.78, alpha: 1)
        xpProgressFill.path = CGPath(rect: CGRect(x: -xpBarWidth / 2, y: -2.5, width: xpBarWidth * xpPct, height: 5), transform: nil)
        xpProgressFill.fillColor = xpReady ? SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1) : SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1)
        #if DEBUG
        testingSpeedLabel.text = testingSpeedTitle()
        testingSpeedLabel.fontColor = testingSpeedIndex == 0 ? SKColor(white: 0.82, alpha: 1) : SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1)
        #endif

        updateBossMeter(width: barWidth)
        updateOperatorPulseHUD()
        updateLoadedRoundHUD()
    }

    func updateLoadedRoundHUD() {
        let ready = player.loadedRoundCooldown <= 0
        loadedRoundLabel.text = player.loadedRound.label
        loadedRoundLabel.fontColor = ready ? player.loadedRound.color : player.loadedRound.color.withAlphaComponent(0.55)
        loadedRoundBack.strokeColor = player.loadedRound.color.withAlphaComponent(ready ? 0.78 : 0.32)
        loadedRoundCooldownLabel.text = ready ? "READY" : String(format: "%.0fs", player.loadedRoundCooldown)
        loadedRoundCooldownLabel.fontColor = ready ? SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1) : SKColor(white: 0.66, alpha: 1)
    }

    func updateBossMeter(width: CGFloat) {
        let pct: CGFloat
        if let bossEnemyID,
           let boss = enemies.first(where: { $0.id == bossEnemyID }) {
            pct = max(0, min(1, boss.hp / boss.maxHP))
            bossMeterLabel.text = currentStage.bossName.uppercased()
            bossMeterFill.fillColor = SKColor(red: 1, green: 0.35, blue: 0.40, alpha: 1)
        } else if bossDefeated {
            pct = 1
            bossMeterLabel.text = "BOSS DOWN"
            bossMeterFill.fillColor = SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1)
        } else if bossSpawned {
            pct = 0
            bossMeterLabel.text = gameOver ? "BOSS BREACHED" : currentStage.bossName.uppercased()
            bossMeterFill.fillColor = SKColor(red: 1, green: 0.35, blue: 0.40, alpha: 1)
        } else {
            pct = max(0, min(1, CGFloat(1 - bossTimer / max(1, currentStage.bossAppearsAt))))
            bossMeterLabel.text = "BOSS IN \(formatTime(bossTimer))"
            bossMeterFill.fillColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1)
        }

        bossMeterFill.path = CGPath(rect: CGRect(x: -width / 2, y: -2.5, width: width * pct, height: 5), transform: nil)
    }

    func updateOperatorPulseHUD() {
        let cooldown = GameBalance.operatorPulseCooldown(rank: save.operatorRank)
        let ready = operatorPulseTimer <= 0
        let pct = ready ? 1 : max(0, min(1, CGFloat(1 - operatorPulseTimer / cooldown)))
        operatorPulseFill.path = CGPath(rect: CGRect(x: -25, y: -25, width: 50, height: 50 * pct), transform: nil)
        operatorPulseFill.fillColor = ready ? SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 0.88) : SKColor(white: 1, alpha: 0.12)
        operatorPulseIcon.alpha = ready ? 1 : 0.24
        operatorPulseLabel.text = ready ? "" : "\(Int(ceil(operatorPulseTimer)))"
        operatorPulseLabel.fontColor = .white
    }
}

private extension GameScene {
    func showOpeningScene() {
        overlayLayer.removeAllChildren()
        hudLayer.isHidden = true

        let dim = SKShapeNode(rect: CGRect(origin: .zero, size: size))
        dim.fillColor = SKColor(white: 0, alpha: 0.36)
        dim.strokeColor = .clear
        overlayLayer.addChild(dim)

        buildHubTopBar()
        buildHubBottomNav()

        guard selectedHubTab == .battle else {
            buildHubSystemPanel(for: selectedHubTab)
            return
        }

        let panelWidth = min(size.width - 28, 374)
        let panelHeight = min(size.height - 94, 580)
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let topY = center.y + panelHeight / 2
        let bottomY = center.y - panelHeight / 2

        let panel = SKShapeNode(rectOf: CGSize(width: panelWidth, height: panelHeight), cornerRadius: 8)
        panel.position = center
        panel.fillColor = SKColor(red: 0.06, green: 0.09, blue: 0.12, alpha: 0.94)
        panel.strokeColor = SKColor(white: 1, alpha: 0.16)
        overlayLayer.addChild(panel)

        let radar = SKShapeNode(circleOfRadius: 42)
        radar.position = CGPoint(x: center.x, y: topY - 62)
        radar.fillColor = SKColor(red: 0.10, green: 0.23, blue: 0.22, alpha: 0.42)
        radar.strokeColor = SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 0.62)
        radar.lineWidth = 2
        radar.glowWidth = 10
        overlayLayer.addChild(radar)

        let relaySprite = SKSpriteNode(imageNamed: "RelayTower")
        relaySprite.size = CGSize(width: 70, height: 108)
        relaySprite.position = CGPoint(x: radar.position.x, y: radar.position.y - 5)
        relaySprite.zPosition = 1
        overlayLayer.addChild(relaySprite)

        let tower = SKShapeNode(rectOf: CGSize(width: 11, height: 54), cornerRadius: 3)
        tower.position = radar.position
        tower.fillColor = SKColor(red: 0.82, green: 0.96, blue: 1, alpha: 1)
        tower.strokeColor = .clear
        tower.alpha = 0.24
        overlayLayer.addChild(tower)

        let signal = SKShapeNode(circleOfRadius: 5)
        signal.position = CGPoint(x: radar.position.x, y: radar.position.y + 31)
        signal.fillColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1)
        signal.strokeColor = .clear
        signal.glowWidth = 12
        overlayLayer.addChild(signal)

        let kicker = makeLabel("THE LAST BROADCAST / RELAY SEVEN", size: 12, weight: "AvenirNext-Heavy", color: SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1))
        kicker.position = CGPoint(x: center.x, y: topY - 126)
        overlayLayer.addChild(kicker)

        let title = makeLabel("Signalfall Survivor", size: 29, weight: "AvenirNext-Heavy", color: .white)
        title.position = CGPoint(x: center.x, y: topY - 164)
        overlayLayer.addChild(title)

        let storyLines = [
            "The Static eats every signal it touches.",
            "Relay Seven keeps the shelter off its map."
        ]
        for (index, line) in storyLines.enumerated() {
            let label = makeLabel(line, size: 14, weight: "AvenirNext-DemiBold", color: SKColor(white: 0.82, alpha: 1))
            label.position = CGPoint(x: center.x, y: topY - 214 - CGFloat(index) * 24)
            overlayLayer.addChild(label)
        }

        let missionLines = [
            "CH \(currentStage.id): \(currentStage.title.uppercased())",
            currentStage.briefing.uppercased(),
            "BOSS: \(currentStage.bossName.uppercased())",
            "INTEL: \(currentStage.threatIntel.uppercased())"
        ]
        for (index, line) in missionLines.enumerated() {
            let node = makeBriefingRow(title: line, width: panelWidth - 54)
            node.position = CGPoint(x: center.x, y: topY - 278 - CGFloat(index) * 36)
            overlayLayer.addChild(node)
        }

        if selectedChapter > 1 {
            let prev = makeButton(title: "<", name: "chapterPrev", size: CGSize(width: 42, height: 34), fill: SKColor(white: 1, alpha: 0.10))
            prev.position = CGPoint(x: center.x - panelWidth / 2 + 48, y: topY - 278)
            overlayLayer.addChild(prev)
        }

        let nextEnabled = selectedChapter < save.highestUnlockedChapter
        if nextEnabled {
            let next = makeButton(title: ">", name: "chapterNext", size: CGSize(width: 42, height: 34), fill: SKColor(white: 1, alpha: 0.10))
            next.position = CGPoint(x: center.x + panelWidth / 2 - 48, y: topY - 278)
            overlayLayer.addChild(next)
        }

        let scrap = makeLabel("Scrap \(save.scrap)   Best \(save.bestScore)", size: 13, weight: "AvenirNext-Heavy", color: SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1))
        scrap.position = CGPoint(x: center.x, y: bottomY + 148)
        overlayLayer.addChild(scrap)

        let metaY = bottomY + 108
        let thirdWidth = (panelWidth - 78) / 3
        let wall = makeMetaButton(title: "Wall \(save.wallTier)", subtitle: metaCostLabel(for: .wall), name: "upgradeWall", size: CGSize(width: thirdWidth, height: 54), affordable: canAffordMetaUpgrade(.wall))
        wall.position = CGPoint(x: center.x - thirdWidth - 12, y: metaY)
        overlayLayer.addChild(wall)

        let operatorButton = makeMetaButton(title: "Op \(save.operatorRank)", subtitle: metaCostLabel(for: .operator), name: "upgradeOperator", size: CGSize(width: thirdWidth, height: 54), affordable: canAffordMetaUpgrade(.operator))
        operatorButton.position = CGPoint(x: center.x, y: metaY)
        overlayLayer.addChild(operatorButton)

        let chip = makeMetaButton(title: "Chip \(save.chipSlots)", subtitle: metaCostLabel(for: .chip), name: "upgradeChip", size: CGSize(width: thirdWidth, height: 54), affordable: canAffordMetaUpgrade(.chip))
        chip.position = CGPoint(x: center.x + thirdWidth + 12, y: metaY)
        overlayLayer.addChild(chip)

        let button = makeButton(title: "Deploy", name: "start", size: CGSize(width: panelWidth - 76, height: 48), fill: SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1), textColor: SKColor(red: 0.02, green: 0.05, blue: 0.07, alpha: 1))
        button.position = CGPoint(x: center.x, y: bottomY + 42)
        overlayLayer.addChild(button)
    }

    func buildHubTopBar() {
        let barWidth = max(320, size.width - 18)
        let bar = SKShapeNode(rectOf: CGSize(width: barWidth, height: 64), cornerRadius: 8)
        bar.position = CGPoint(x: size.width / 2, y: size.height - 42)
        bar.fillColor = SKColor(red: 0.04, green: 0.06, blue: 0.08, alpha: 0.88)
        bar.strokeColor = SKColor(white: 1, alpha: 0.14)
        overlayLayer.addChild(bar)

        let avatarBack = SKShapeNode(rectOf: CGSize(width: 50, height: 50), cornerRadius: 8)
        avatarBack.position = CGPoint(x: 40, y: size.height - 42)
        avatarBack.fillColor = SKColor(red: 0.08, green: 0.14, blue: 0.16, alpha: 1)
        avatarBack.strokeColor = SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 0.42)
        overlayLayer.addChild(avatarBack)

        let avatar = SKSpriteNode(imageNamed: "Commander")
        avatar.size = CGSize(width: 46, height: 58)
        avatar.position = CGPoint(x: 40, y: size.height - 40)
        avatar.zPosition = 1
        overlayLayer.addChild(avatar)

        let name = makeLabel("Relay Warden", size: 13, weight: "AvenirNext-Heavy", color: .white)
        name.horizontalAlignmentMode = .left
        name.position = CGPoint(x: 72, y: size.height - 33)
        overlayLayer.addChild(name)

        let level = makeLabel("Lv \(save.operatorRank + 1)", size: 10, weight: "AvenirNext-Heavy", color: SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1))
        level.horizontalAlignmentMode = .left
        level.position = CGPoint(x: 72, y: size.height - 54)
        overlayLayer.addChild(level)

        let pillY = size.height - 42
        makeResourcePill("Scrap \(save.scrap)", position: CGPoint(x: size.width - 162, y: pillY + 13), color: SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1))
        makeResourcePill("Best \(save.bestScore)", position: CGPoint(x: size.width - 162, y: pillY - 13), color: SKColor(red: 0.25, green: 0.84, blue: 1, alpha: 1))
        makeResourcePill("Wall \(save.wallTier)", position: CGPoint(x: size.width - 56, y: pillY), color: SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1))
    }

    func buildHubBottomNav() {
        let navHeight: CGFloat = 76
        let back = SKShapeNode(rect: CGRect(x: 0, y: 0, width: size.width, height: navHeight))
        back.fillColor = SKColor(red: 0.05, green: 0.04, blue: 0.04, alpha: 0.92)
        back.strokeColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 0.28)
        back.lineWidth = 2
        overlayLayer.addChild(back)

        let tabs = HubTab.visibleTabs
        let itemWidth = size.width / CGFloat(tabs.count)
        for (index, tab) in tabs.enumerated() {
            let action = "hub:\(tab.rawValue)"
            let x = itemWidth * CGFloat(index) + itemWidth / 2
            let selected = tab == selectedHubTab

            let tile = SKShapeNode(rectOf: CGSize(width: max(42, itemWidth - 5), height: 56), cornerRadius: 7)
            tile.name = action
            tile.position = CGPoint(x: x, y: 36)
            tile.fillColor = selected ? SKColor(red: 0.92, green: 0.48, blue: 0.08, alpha: 0.96) : SKColor(white: 1, alpha: 0.06)
            tile.strokeColor = selected ? SKColor(red: 1, green: 0.88, blue: 0.36, alpha: 0.86) : SKColor(white: 1, alpha: 0.10)
            tile.lineWidth = selected ? 2 : 1
            overlayLayer.addChild(tile)

            let iconBack = SKShapeNode(rectOf: CGSize(width: 25, height: 25), cornerRadius: 6)
            iconBack.name = action
            iconBack.position = CGPoint(x: x, y: 47)
            iconBack.fillColor = selected ? SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 0.28) : SKColor(white: 1, alpha: 0.08)
            iconBack.strokeColor = selected ? SKColor(white: 1, alpha: 0.44) : SKColor(white: 1, alpha: 0.12)
            overlayLayer.addChild(iconBack)

            let icon = SKSpriteNode(imageNamed: tab.iconTextureName)
            icon.name = action
            icon.size = CGSize(width: 27, height: 27)
            icon.position = CGPoint(x: x, y: 46)
            icon.zPosition = 1
            overlayLayer.addChild(icon)

            let label = makeLabel(tab.shortTitle, size: 9, weight: "AvenirNext-Heavy", color: selected ? .white : SKColor(white: 0.72, alpha: 1))
            label.name = action
            label.position = CGPoint(x: x, y: 15)
            overlayLayer.addChild(label)

            if tab.hasNotificationBadge {
                makeNotificationDot(at: CGPoint(x: x + itemWidth * 0.27, y: 61), name: action)
            }
        }
    }

    func buildHubSystemPanel(for tab: HubTab) {
        let panelWidth = min(size.width - 28, 374)
        let availableTop = size.height - 96
        let availableBottom: CGFloat = 92
        let panelHeight = min(max(380, availableTop - availableBottom), 548)
        let center = CGPoint(x: size.width / 2, y: (availableTop + availableBottom) / 2)
        let topY = center.y + panelHeight / 2
        let bottomY = center.y - panelHeight / 2

        let panel = SKShapeNode(rectOf: CGSize(width: panelWidth, height: panelHeight), cornerRadius: 8)
        panel.position = center
        panel.fillColor = SKColor(red: 0.06, green: 0.09, blue: 0.12, alpha: 0.95)
        panel.strokeColor = SKColor(white: 1, alpha: 0.16)
        overlayLayer.addChild(panel)

        let crest = SKShapeNode(rectOf: CGSize(width: 72, height: 72), cornerRadius: 12)
        crest.position = CGPoint(x: center.x, y: topY - 58)
        crest.fillColor = hubAccentColor(for: tab).withAlphaComponent(0.16)
        crest.strokeColor = hubAccentColor(for: tab).withAlphaComponent(0.72)
        crest.lineWidth = 2
        crest.glowWidth = 8
        overlayLayer.addChild(crest)

        let crestIcon = SKSpriteNode(imageNamed: tab.iconTextureName)
        crestIcon.size = CGSize(width: 58, height: 58)
        crestIcon.position = CGPoint(x: center.x, y: topY - 58)
        crestIcon.zPosition = 1
        overlayLayer.addChild(crestIcon)

        let kicker = makeLabel("COMMAND HUB", size: 11, weight: "AvenirNext-Heavy", color: hubAccentColor(for: tab))
        kicker.position = CGPoint(x: center.x, y: topY - 112)
        overlayLayer.addChild(kicker)

        let title = makeLabel(tab.title, size: 25, weight: "AvenirNext-Heavy", color: .white)
        title.position = CGPoint(x: center.x, y: topY - 146)
        overlayLayer.addChild(title)

        let lines = wrappedLines(tab.detail, maxCharacters: 42)
        for (index, line) in lines.prefix(2).enumerated() {
            let label = makeLabel(line, size: 13, weight: "AvenirNext-DemiBold", color: SKColor(white: 0.80, alpha: 1))
            label.position = CGPoint(x: center.x, y: topY - 180 - CGFloat(index) * 20)
            overlayLayer.addChild(label)
        }

        let cards = hubPanelCards(for: tab)
        let cardSize = CGSize(width: (panelWidth - 54) / 2, height: 82)
        let cardsStartY = topY - 258
        for (index, cardData) in cards.enumerated() {
            let card = makeHubSystemCard(cardData, index: index, size: cardSize, tab: tab)
            let column = CGFloat(index % 2)
            let row = CGFloat(index / 2)
            card.position = CGPoint(
                x: center.x - cardSize.width / 2 - 10 + column * (cardSize.width + 20),
                y: cardsStartY - row * 92
            )
            overlayLayer.addChild(card)
        }

        let status = makeLabel("CH \(selectedChapter)   SCRAP \(save.scrap)   BEST \(save.bestScore)", size: 12, weight: "AvenirNext-Heavy", color: SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1))
        status.position = CGPoint(x: center.x, y: bottomY + 92)
        overlayLayer.addChild(status)

        let cta = makeButton(title: "Go To Battle", name: "hub:battle", size: CGSize(width: panelWidth - 78, height: 46), fill: SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1), textColor: SKColor(red: 0.02, green: 0.05, blue: 0.07, alpha: 1))
        cta.position = CGPoint(x: center.x, y: bottomY + 38)
        overlayLayer.addChild(cta)
    }

    func hubPanelCards(for tab: HubTab) -> [HubPanelCard] {
        switch tab {
        case .shop:
            let today = GameBalance.shopSupplyDropDayKey()
            let dropAvailable = save.shopSupplyDropDay != today
            return [
                HubPanelCard(
                    title: "Daily Supply",
                    detail: "+\(GameBalance.shopSupplyDropScrap) scrap",
                    action: "claimShopDrop",
                    state: dropAvailable ? "Claim" : "Claimed",
                    isHighlighted: dropAvailable,
                    isEnabled: dropAvailable
                ),
                HubPanelCard(title: "Wall Kit", detail: metaCostLabel(for: .wall), action: "upgradeWall", state: canAffordMetaUpgrade(.wall) ? "Buy" : "Need", isHighlighted: canAffordMetaUpgrade(.wall), isEnabled: metaUpgradeCost(for: .wall) > 0),
                HubPanelCard(title: "Operator Token", detail: metaCostLabel(for: .operator), action: "upgradeOperator", state: canAffordMetaUpgrade(.operator) ? "Buy" : "Need", isHighlighted: canAffordMetaUpgrade(.operator), isEnabled: metaUpgradeCost(for: .operator) > 0),
                HubPanelCard(title: "Chip License", detail: metaCostLabel(for: .chip), action: "upgradeChip", state: canAffordMetaUpgrade(.chip) ? "Buy" : "Need", isHighlighted: canAffordMetaUpgrade(.chip), isEnabled: metaUpgradeCost(for: .chip) > 0)
            ]
        case .operatorDeck:
            return [
                HubPanelCard(title: "Operator Rank \(save.operatorRank)", detail: "Pulse repair \(Int(GameBalance.operatorPulseRepair(rank: save.operatorRank)))", action: "upgradeOperator", state: metaCostLabel(for: .operator), isHighlighted: canAffordMetaUpgrade(.operator), isEnabled: metaUpgradeCost(for: .operator) > 0),
                HubPanelCard(title: "Chip Slots \(save.chipSlots)", detail: "Fire rate and magnet", action: "upgradeChip", state: metaCostLabel(for: .chip), isHighlighted: canAffordMetaUpgrade(.chip), isEnabled: metaUpgradeCost(for: .chip) > 0),
                HubPanelCard(title: "Pulse Cooldown", detail: "\(Int(GameBalance.operatorPulseCooldown(rank: save.operatorRank))) sec", action: "upgradeOperator", state: "Train", isHighlighted: false, isEnabled: metaUpgradeCost(for: .operator) > 0),
                HubPanelCard(title: "Test Build", detail: "Deploy current loadout", action: "hub:battle", state: "Go", isHighlighted: true, isEnabled: true)
            ]
        case .core:
            return [
                HubPanelCard(title: "Core Slots \(save.chipSlots)", detail: "More starting tuning", action: "upgradeChip", state: metaCostLabel(for: .chip), isHighlighted: canAffordMetaUpgrade(.chip), isEnabled: metaUpgradeCost(for: .chip) > 0),
                HubPanelCard(title: "Synthesis Lab", detail: "Combos unlock in run", action: "hub:battle", state: "Test", isHighlighted: false, isEnabled: true),
                HubPanelCard(title: "Rapid Core", detail: "First card priority", action: "hub:battle", state: "Trial", isHighlighted: false, isEnabled: true),
                HubPanelCard(title: "Pulse Link", detail: "Operator synergy", action: "upgradeOperator", state: metaCostLabel(for: .operator), isHighlighted: canAffordMetaUpgrade(.operator), isEnabled: metaUpgradeCost(for: .operator) > 0)
            ]
        case .base:
            return [
                HubPanelCard(title: "Wall Tier \(save.wallTier)", detail: "More base HP", action: "upgradeWall", state: metaCostLabel(for: .wall), isHighlighted: canAffordMetaUpgrade(.wall), isEnabled: metaUpgradeCost(for: .wall) > 0),
                HubPanelCard(title: "Research", detail: "Pulse repair and damage", action: "upgradeOperator", state: metaCostLabel(for: .operator), isHighlighted: canAffordMetaUpgrade(.operator), isEnabled: metaUpgradeCost(for: .operator) > 0),
                HubPanelCard(title: "Core Bench", detail: "Chip slot expansion", action: "upgradeChip", state: metaCostLabel(for: .chip), isHighlighted: canAffordMetaUpgrade(.chip), isEnabled: metaUpgradeCost(for: .chip) > 0),
                HubPanelCard(title: "Defense Test", detail: "Enter combat sortie", action: "hub:battle", state: "Deploy", isHighlighted: true, isEnabled: true)
            ]
        default:
            return tab.systemCards.enumerated().map { index, title in
                HubPanelCard(title: title, detail: tab.detail, action: index == 0 ? "hub:battle" : nil, state: index == 0 ? "Go" : "Soon", isHighlighted: index == 0, isEnabled: index == 0)
            }
        }
    }

    func makeHubSystemCard(_ data: HubPanelCard, index: Int, size: CGSize, tab: HubTab) -> SKNode {
        let container = SKNode()
        let accent = hubAccentColor(for: tab)
        if data.isEnabled, let action = data.action {
            container.name = action
        }

        let card = SKShapeNode(rectOf: size, cornerRadius: 8)
        card.name = container.name
        card.fillColor = data.isHighlighted ? accent.withAlphaComponent(0.18) : SKColor(white: 1, alpha: data.isEnabled ? 0.075 : 0.04)
        card.strokeColor = data.isHighlighted ? accent.withAlphaComponent(0.68) : SKColor(white: 1, alpha: data.isEnabled ? 0.12 : 0.07)
        card.lineWidth = data.isHighlighted ? 2 : 1
        container.addChild(card)

        let badge = SKShapeNode(rectOf: CGSize(width: 42, height: 42), cornerRadius: 8)
        badge.name = container.name
        badge.position = CGPoint(x: -size.width / 2 + 32, y: 0)
        badge.fillColor = SKColor(red: 0.03, green: 0.05, blue: 0.07, alpha: 0.78)
        badge.strokeColor = accent.withAlphaComponent(0.42)
        container.addChild(badge)

        let icon = makeLabel(hubCardGlyph(for: tab, index: index), size: 17, weight: "AvenirNext-Heavy", color: accent)
        icon.name = container.name
        icon.verticalAlignmentMode = .center
        icon.position = badge.position
        container.addChild(icon)

        let titleLabel = makeLabel(data.title, size: 13, weight: "AvenirNext-Heavy", color: data.isEnabled ? .white : SKColor(white: 0.62, alpha: 1))
        titleLabel.name = container.name
        titleLabel.horizontalAlignmentMode = .left
        titleLabel.position = CGPoint(x: -size.width / 2 + 62, y: 15)
        container.addChild(titleLabel)

        let detail = makeLabel(data.detail, size: 9, weight: "AvenirNext-DemiBold", color: SKColor(white: data.isEnabled ? 0.70 : 0.48, alpha: 1))
        detail.name = container.name
        detail.horizontalAlignmentMode = .left
        detail.position = CGPoint(x: -size.width / 2 + 62, y: -5)
        container.addChild(detail)

        let stateLabel = makeLabel(data.state, size: 10, weight: "AvenirNext-Heavy", color: data.isHighlighted ? accent : SKColor(white: data.isEnabled ? 0.66 : 0.42, alpha: 1))
        stateLabel.name = container.name
        stateLabel.horizontalAlignmentMode = .left
        stateLabel.position = CGPoint(x: -size.width / 2 + 62, y: -24)
        container.addChild(stateLabel)

        if data.isHighlighted || (tab.hasNotificationBadge && index == 1) {
            makeNotificationDot(at: CGPoint(x: size.width / 2 - 12, y: size.height / 2 - 12), parent: container)
        }

        return container
    }

    func makeResourcePill(_ text: String, position: CGPoint, color: SKColor) {
        let width = max(74, CGFloat(text.count) * 6.4 + 24)
        let pill = SKShapeNode(rectOf: CGSize(width: width, height: 19), cornerRadius: 9.5)
        pill.position = position
        pill.fillColor = SKColor(white: 1, alpha: 0.08)
        pill.strokeColor = color.withAlphaComponent(0.36)
        overlayLayer.addChild(pill)

        let pip = SKShapeNode(circleOfRadius: 4)
        pip.position = CGPoint(x: position.x - width / 2 + 11, y: position.y)
        pip.fillColor = color
        pip.strokeColor = .clear
        overlayLayer.addChild(pip)

        let label = makeLabel(text, size: 10, weight: "AvenirNext-Heavy", color: .white)
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .left
        label.position = CGPoint(x: position.x - width / 2 + 20, y: position.y - 1)
        overlayLayer.addChild(label)
    }

    func makeNotificationDot(at point: CGPoint, name: String? = nil, parent: SKNode? = nil) {
        let dot = SKShapeNode(circleOfRadius: 5)
        dot.name = name
        dot.position = point
        dot.fillColor = SKColor(red: 1, green: 0.19, blue: 0.12, alpha: 1)
        dot.strokeColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1)
        dot.lineWidth = 1.5
        dot.zPosition = 4
        if let parent {
            parent.addChild(dot)
        } else {
            overlayLayer.addChild(dot)
        }
    }

    func hubAccentColor(for tab: HubTab) -> SKColor {
        switch tab {
        case .shop:
            return SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1)
        case .operatorDeck:
            return SKColor(red: 1, green: 0.42, blue: 0.30, alpha: 1)
        case .core:
            return SKColor(red: 0.25, green: 0.84, blue: 1, alpha: 1)
        case .battle:
            return SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1)
        case .base:
            return SKColor(red: 0.76, green: 0.60, blue: 1, alpha: 1)
        case .legion:
            return SKColor(red: 1, green: 0.54, blue: 0.16, alpha: 1)
        case .expedition:
            return SKColor(red: 0.70, green: 1, blue: 0.72, alpha: 1)
        }
    }

    func hubCardGlyph(for tab: HubTab, index: Int) -> String {
        let glyphs: [HubTab: [String]] = [
            .shop: ["R", "C", "D", "$"],
            .operatorDeck: ["O", "E", "G", "I"],
            .core: ["S", "T", "F", "L"],
            .battle: ["C", "N", "R", ">"],
            .base: ["R", "T", "D", "X"],
            .legion: ["H", "+", "S", "!"],
            .expedition: ["M", "O", "E", "B"]
        ]
        let values = glyphs[tab] ?? ["*"]
        return values.indices.contains(index) ? values[index] : "*"
    }

    func wrappedLines(_ text: String, maxCharacters: Int) -> [String] {
        var lines: [String] = []
        var current = ""

        for word in text.split(separator: " ") {
            let next = current.isEmpty ? String(word) : "\(current) \(word)"
            if next.count > maxCharacters, !current.isEmpty {
                lines.append(current)
                current = String(word)
            } else {
                current = next
            }
        }

        if !current.isEmpty {
            lines.append(current)
        }

        return lines
    }

    func showMessage(title: String, detail: String, subdetail: String? = nil, buttonTitle: String, buttonAction: String = "start") {
        overlayLayer.removeAllChildren()

        let dim = SKShapeNode(rect: CGRect(origin: .zero, size: size))
        dim.fillColor = SKColor(white: 0, alpha: 0.48)
        dim.strokeColor = .clear
        overlayLayer.addChild(dim)

        let panelWidth = min(size.width - 34, 352)
        let panelHeight: CGFloat = subdetail == nil ? 236 : 268
        let panel = SKShapeNode(rectOf: CGSize(width: panelWidth, height: panelHeight), cornerRadius: 8)
        panel.position = CGPoint(x: size.width / 2, y: size.height / 2)
        panel.fillColor = SKColor(red: 0.07, green: 0.10, blue: 0.14, alpha: 0.96)
        panel.strokeColor = SKColor(white: 1, alpha: 0.16)
        overlayLayer.addChild(panel)

        let kicker = makeLabel("RELAY WARDEN", size: 12, weight: "AvenirNext-Heavy", color: SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1))
        kicker.position = CGPoint(x: size.width / 2, y: size.height / 2 + panelHeight / 2 - 36)
        overlayLayer.addChild(kicker)

        let titleLabel = makeLabel(title, size: 27, weight: "AvenirNext-Heavy", color: .white)
        titleLabel.position = CGPoint(x: size.width / 2, y: size.height / 2 + panelHeight / 2 - 76)
        overlayLayer.addChild(titleLabel)

        let detailLabel = makeLabel(detail, size: 15, weight: "AvenirNext-DemiBold", color: SKColor(white: 0.82, alpha: 1))
        detailLabel.position = CGPoint(x: size.width / 2, y: size.height / 2 + 8)
        overlayLayer.addChild(detailLabel)

        if let subdetail {
            let subdetailLabel = makeLabel(subdetail, size: 13, weight: "AvenirNext-Heavy", color: SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1))
            subdetailLabel.position = CGPoint(x: size.width / 2, y: size.height / 2 - 20)
            overlayLayer.addChild(subdetailLabel)
        }

        let button = makeButton(title: buttonTitle, name: buttonAction, size: CGSize(width: panelWidth - 80, height: 48), fill: SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1), textColor: SKColor(red: 0.02, green: 0.05, blue: 0.07, alpha: 1))
        button.position = CGPoint(x: size.width / 2, y: size.height / 2 - panelHeight / 2 + 48)
        overlayLayer.addChild(button)
    }

    func makeBriefingRow(title: String, width: CGFloat) -> SKNode {
        let container = SKNode()

        let row = SKShapeNode(rectOf: CGSize(width: width, height: 28), cornerRadius: 6)
        row.fillColor = SKColor(white: 1, alpha: 0.07)
        row.strokeColor = SKColor(white: 1, alpha: 0.10)
        container.addChild(row)

        let pip = SKShapeNode(circleOfRadius: 4)
        pip.position = CGPoint(x: -width / 2 + 20, y: 0)
        pip.fillColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1)
        pip.strokeColor = .clear
        container.addChild(pip)

        let label = makeLabel(title, size: 12, weight: "AvenirNext-Heavy", color: SKColor(white: 0.90, alpha: 1))
        label.horizontalAlignmentMode = .left
        label.verticalAlignmentMode = .center
        label.position = CGPoint(x: -width / 2 + 36, y: -1)
        container.addChild(label)

        return container
    }

    func makeUpgradeCard(_ upgrade: UpgradeKind, index: Int, width: CGFloat) -> SKNode {
        let container = SKNode()
        container.name = "upgrade:\(index)"

        let card = SKShapeNode(rectOf: CGSize(width: width, height: 72), cornerRadius: 8)
        card.name = container.name
        card.fillColor = SKColor(white: 1, alpha: 0.08)
        card.strokeColor = SKColor(white: 1, alpha: 0.13)
        container.addChild(card)

        let iconBack = SKShapeNode(rectOf: CGSize(width: 46, height: 46), cornerRadius: 8)
        iconBack.name = container.name
        iconBack.position = CGPoint(x: -width / 2 + 38, y: 0)
        iconBack.fillColor = SKColor(red: 0.04, green: 0.07, blue: 0.09, alpha: 0.72)
        iconBack.strokeColor = upgrade.color.withAlphaComponent(0.36)
        iconBack.glowWidth = 5
        container.addChild(iconBack)

        let icon = SKSpriteNode(imageNamed: upgrade.iconTextureName)
        icon.name = container.name
        icon.position = iconBack.position
        icon.size = CGSize(width: 42, height: 42)
        icon.zPosition = 1
        container.addChild(icon)

        let title = makeLabel(upgrade.title, size: 18, weight: "AvenirNext-Heavy", color: .white)
        title.name = container.name
        title.horizontalAlignmentMode = .left
        title.position = CGPoint(x: -width / 2 + 72, y: 9)
        container.addChild(title)

        let currentLevel = player.level(of: upgrade)
        let detail = makeLabel("\(upgrade.detail)  Lv \(currentLevel + 1)/\(upgrade.maxLevel)", size: 13, weight: "AvenirNext-DemiBold", color: SKColor(white: 0.78, alpha: 1))
        detail.name = container.name
        detail.horizontalAlignmentMode = .left
        detail.position = CGPoint(x: -width / 2 + 72, y: -17)
        container.addChild(detail)

        return container
    }

    func makeButton(title: String, name: String, size: CGSize, fill: SKColor, textColor: SKColor = .white) -> SKNode {
        let container = SKNode()
        container.name = name

        let shape = SKShapeNode(rectOf: size, cornerRadius: 8)
        shape.name = name
        shape.fillColor = fill
        shape.strokeColor = SKColor(white: 1, alpha: 0.16)
        container.addChild(shape)

        let label = makeLabel(title, size: 17, weight: "AvenirNext-Heavy", color: textColor)
        label.name = name
        label.verticalAlignmentMode = .center
        label.position = CGPoint(x: 0, y: -1)
        container.addChild(label)

        return container
    }

    func makeLoadedRoundButton() -> SKNode {
        let container = SKNode()
        container.name = "cycleRound"
        container.zPosition = 20

        loadedRoundBack = SKShapeNode(rectOf: CGSize(width: 56, height: 56), cornerRadius: 8)
        loadedRoundBack.name = container.name
        loadedRoundBack.fillColor = SKColor(red: 0.04, green: 0.07, blue: 0.09, alpha: 0.82)
        loadedRoundBack.strokeColor = player.loadedRound.color.withAlphaComponent(0.6)
        loadedRoundBack.lineWidth = 2
        container.addChild(loadedRoundBack)

        loadedRoundLabel = makeLabel(player.loadedRound.label, size: 24, weight: "AvenirNext-Heavy", color: player.loadedRound.color)
        loadedRoundLabel.name = container.name
        loadedRoundLabel.verticalAlignmentMode = .center
        loadedRoundLabel.position = CGPoint(x: 0, y: 4)
        container.addChild(loadedRoundLabel)

        loadedRoundCooldownLabel = makeLabel("", size: 10, weight: "AvenirNext-DemiBold", color: SKColor(white: 0.66, alpha: 1))
        loadedRoundCooldownLabel.name = container.name
        loadedRoundCooldownLabel.verticalAlignmentMode = .center
        loadedRoundCooldownLabel.position = CGPoint(x: 0, y: -16)
        container.addChild(loadedRoundCooldownLabel)

        return container
    }

    func makeOperatorPulseButton() -> SKNode {
        let container = SKNode()
        container.name = "operatorPulse"
        container.zPosition = 20

        let back = SKShapeNode(rectOf: CGSize(width: 56, height: 56), cornerRadius: 8)
        back.name = container.name
        back.fillColor = SKColor(red: 0.04, green: 0.07, blue: 0.09, alpha: 0.82)
        back.strokeColor = SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 0.42)
        back.lineWidth = 2
        container.addChild(back)

        operatorPulseFill = SKShapeNode(rect: CGRect(x: -25, y: -25, width: 50, height: 50), cornerRadius: 6)
        operatorPulseFill.name = container.name
        operatorPulseFill.strokeColor = .clear
        operatorPulseFill.zPosition = 1
        container.addChild(operatorPulseFill)

        operatorPulseIcon = SKSpriteNode(imageNamed: "IconOperatorPulse")
        operatorPulseIcon.name = container.name
        operatorPulseIcon.size = CGSize(width: 38, height: 38)
        operatorPulseIcon.zPosition = 2
        container.addChild(operatorPulseIcon)

        operatorPulseLabel = makeLabel("", size: 17, weight: "AvenirNext-Heavy", color: .white)
        operatorPulseLabel.name = container.name
        operatorPulseLabel.verticalAlignmentMode = .center
        operatorPulseLabel.zPosition = 3
        container.addChild(operatorPulseLabel)

        return container
    }

    func makeTestingSpeedButton() -> SKNode {
        let container = SKNode()
        container.name = "cycleSpeed"
        container.zPosition = 22

        let back = SKShapeNode(rectOf: CGSize(width: 56, height: 30), cornerRadius: 8)
        back.name = container.name
        back.fillColor = SKColor(red: 0.04, green: 0.07, blue: 0.09, alpha: 0.82)
        back.strokeColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 0.42)
        back.lineWidth = 2
        container.addChild(back)

        testingSpeedLabel = makeLabel(testingSpeedTitle(), size: 13, weight: "AvenirNext-Heavy", color: SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1))
        testingSpeedLabel.name = container.name
        testingSpeedLabel.verticalAlignmentMode = .center
        testingSpeedLabel.position = CGPoint(x: 0, y: -1)
        container.addChild(testingSpeedLabel)

        return container
    }

    func makeMetaButton(title: String, subtitle: String, name: String, size: CGSize, affordable: Bool) -> SKNode {
        let container = SKNode()
        container.name = name

        let shape = SKShapeNode(rectOf: size, cornerRadius: 8)
        shape.name = name
        shape.fillColor = affordable ? SKColor(white: 1, alpha: 0.10) : SKColor(white: 1, alpha: 0.045)
        shape.strokeColor = affordable ? SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 0.44) : SKColor(white: 1, alpha: 0.10)
        container.addChild(shape)

        let titleLabel = makeLabel(title, size: 13, weight: "AvenirNext-Heavy", color: .white)
        titleLabel.name = name
        titleLabel.position = CGPoint(x: 0, y: 8)
        container.addChild(titleLabel)

        let subtitleLabel = makeLabel(subtitle, size: 10, weight: "AvenirNext-DemiBold", color: affordable ? SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1) : SKColor(white: 0.62, alpha: 1))
        subtitleLabel.name = name
        subtitleLabel.position = CGPoint(x: 0, y: -13)
        container.addChild(subtitleLabel)

        return container
    }

    func makeLabel(_ text: String, size: CGFloat, weight: String, color: SKColor) -> SKLabelNode {
        let label = SKLabelNode(fontNamed: weight)
        label.text = text
        label.fontSize = size
        label.fontColor = color
        label.verticalAlignmentMode = .baseline
        label.horizontalAlignmentMode = .center
        return label
    }
}

private extension GameScene {
    func completeRun(victory didWin: Bool) {
        guard !runRewardClaimed else { return }
        runRewardClaimed = true
        running = false
        victory = didWin
        gameOver = !didWin

        let award = GameBalance.scrapAward(score: score, chapter: currentStage.id, victory: didWin)
        let previousUnlockedChapter = save.highestUnlockedChapter
        save.scrap += award
        save.bestScore = max(save.bestScore, score)
        if didWin {
            save.highestUnlockedChapter = max(save.highestUnlockedChapter, min(currentStage.id + 1, GameBalance.chapters.count))
        }
        save = save.normalized()
        save.write()

        let metaHint = GameBalance.metaUpgradeHint(scrap: save.scrap, wallTier: save.wallTier, operatorRank: save.operatorRank, chipSlots: save.chipSlots)
        let progressionHint: String
        if didWin, save.highestUnlockedChapter > previousUnlockedChapter {
            progressionHint = "Unlocked CH \(save.highestUnlockedChapter)  \(metaHint)"
        } else {
            progressionHint = "Scrap \(save.scrap)  \(metaHint)"
        }

        if didWin {
            playSound("victory.wav")
            showMessage(
                title: "Broadcast Held",
                detail: "CH \(currentStage.id) clear  +\(award) scrap  Score \(score)",
                subdetail: progressionHint,
                buttonTitle: "Continue",
                buttonAction: "restart"
            )
        } else {
            showMessage(
                title: "Wall Breached",
                detail: "Held \(formatTime(elapsed))  +\(award) scrap  Score \(score)",
                subdetail: progressionHint,
                buttonTitle: "Retry",
                buttonAction: "restart"
            )
        }
    }

    func purchaseMetaUpgrade(_ type: MetaUpgradeType) {
        guard !running else { return }
        let cost = metaUpgradeCost(for: type)
        guard cost > 0, save.scrap >= cost else {
            addFloatingText("NEED SCRAP", at: CGPoint(x: size.width / 2, y: size.height / 2 - 210), color: SKColor(red: 1, green: 0.35, blue: 0.40, alpha: 1))
            return
        }

        save.scrap -= cost
        switch type {
        case .wall:
            save.wallTier += 1
        case .operator:
            save.operatorRank += 1
        case .chip:
            save.chipSlots += 1
        }
        save = save.normalized()
        save.write()
        playSound("level_up.wav")
        showOpeningScene()
    }

    func metaUpgradeCost(for type: MetaUpgradeType) -> Int {
        switch type {
        case .wall:
            guard save.wallTier < GameBalance.maxWallTier else { return 0 }
            return GameBalance.wallUpgradeCost(for: save.wallTier)
        case .operator:
            guard save.operatorRank < GameBalance.maxOperatorRank else { return 0 }
            return GameBalance.operatorUpgradeCost(for: save.operatorRank)
        case .chip:
            guard save.chipSlots < GameBalance.maxChipSlots else { return 0 }
            return GameBalance.chipUpgradeCost(for: save.chipSlots)
        }
    }

    func canAffordMetaUpgrade(_ type: MetaUpgradeType) -> Bool {
        let cost = metaUpgradeCost(for: type)
        return cost > 0 && save.scrap >= cost
    }

    func metaCostLabel(for type: MetaUpgradeType) -> String {
        let cost = metaUpgradeCost(for: type)
        return cost == 0 ? "MAX" : "\(cost)"
    }

    func setFocusX(_ x: CGFloat) {
        focusX = clampedArenaX(x)
        focusReticle.removeFromParent()

        let path = CGMutablePath()
        path.move(to: CGPoint(x: -18, y: 0))
        path.addLine(to: CGPoint(x: -6, y: 0))
        path.move(to: CGPoint(x: 6, y: 0))
        path.addLine(to: CGPoint(x: 18, y: 0))
        path.move(to: CGPoint(x: 0, y: -18))
        path.addLine(to: CGPoint(x: 0, y: -6))
        path.move(to: CGPoint(x: 0, y: 6))
        path.addLine(to: CGPoint(x: 0, y: 18))

        focusReticle = SKShapeNode(path: path)
        focusReticle.position = CGPoint(x: focusX ?? size.width / 2, y: size.height * 0.62)
        focusReticle.strokeColor = SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 0.78)
        focusReticle.lineWidth = 2
        focusReticle.glowWidth = 8
        focusReticle.zPosition = 76
        worldLayer.addChild(focusReticle)
    }

    func nearestEnemyPosition(from point: CGPoint, range: CGFloat) -> CGPoint? {
        var best: CGPoint?
        var bestDistance = range
        for enemy in enemies {
            let distance = point.distance(to: enemy.node.position)
            let focusPenalty = focusX.map { abs(enemy.node.position.x - $0) * 0.34 } ?? 0
            let score = distance + focusPenalty
            if score < bestDistance {
                bestDistance = score
                best = enemy.node.position
            }
        }
        return best
    }

    func densestEnemyPosition() -> CGPoint? {
        var bestPosition: CGPoint?
        var bestScore: CGFloat = 0
        for enemy in enemies {
            var score: CGFloat = 0
            for other in enemies {
                let distance = enemy.node.position.distance(to: other.node.position)
                if distance < 125 {
                    score += 1 + (125 - distance) / 125
                }
            }
            if score > bestScore {
                bestScore = score
                bestPosition = enemy.node.position
            }
        }
        return bestScore >= 1 ? bestPosition : nil
    }

    func dronePosition(index: Int, angle: CGFloat) -> CGPoint {
        let radius = 40 + CGFloat(index) * 9
        return CGPoint(
            x: playerNode.position.x + CGFloat(cos(Double(angle + CGFloat(index) * 2.1))) * radius,
            y: playerNode.position.y + 22 + CGFloat(sin(Double(angle + CGFloat(index) * 2.1))) * radius * 0.55
        )
    }

    func angle(from start: CGPoint, to target: CGPoint) -> CGFloat {
        CGFloat(atan2(Double(target.y - start.y), Double(target.x - start.x)))
    }

    func clampedArenaX(_ x: CGFloat) -> CGFloat {
        max(38, min(size.width - 38, x))
    }

    func arenaLaneCount() -> Int {
        max(3, min(6, Int(size.width / 74)))
    }

    func laneIndex(for x: CGFloat, laneCount: Int) -> Int {
        guard laneCount > 0 else { return 0 }
        let laneWidth = size.width / CGFloat(laneCount)
        return max(0, min(laneCount - 1, Int(x / max(1, laneWidth))))
    }

    func formatTime(_ seconds: TimeInterval) -> String {
        GameBalance.formatTime(seconds)
    }

    func testingSpeedTitle() -> String {
        "\(Int(testingSpeedMultiplier))x"
    }

    func moduleSummary() -> String {
        var modules: [String] = []
        if player.split > 0 { modules.append("Split\(player.split)") }
        if player.pierce > 0 { modules.append("Pierce\(player.pierce)") }
        if player.frost > 0 { modules.append("Cryo") }
        if player.drones > 0 { modules.append("Drone\(player.drones)") }
        if player.mortar > 0 { modules.append("Mortar\(player.mortar)") }
        if player.chain > 0 { modules.append("Spark\(player.chain)") }
        if player.beam > 0 { modules.append("Beam\(player.beam)") }
        if let firstSynthesis = player.synthesis.first {
            modules.insert(firstSynthesis.title, at: 0)
        }
        return modules.isEmpty ? "Core Rifle" : modules.prefix(3).joined(separator: " ")
    }

    func synthesisColor(_ synthesis: SynthesisKind) -> SKColor {
        switch synthesis {
        case .stormLance: return SKColor(red: 0.88, green: 0.96, blue: 1, alpha: 1)
        case .glacialArray: return SKColor(red: 0.45, green: 0.85, blue: 1, alpha: 1)
        case .droneHive: return SKColor(red: 0.75, green: 0.66, blue: 1, alpha: 1)
        case .bastionCircuit: return SKColor(red: 0.56, green: 0.95, blue: 0.31, alpha: 1)
        case .dawnPrism: return SKColor(red: 1, green: 0.79, blue: 0.32, alpha: 1)
        }
    }

    func startAmbienceIfNeeded() {
        guard ambienceNode == nil else { return }
        let node = SKAudioNode(fileNamed: "ambient_static.wav")
        node.autoplayLooped = true
        node.isPositional = false
        node.run(SKAction.changeVolume(to: 0.18, duration: 0))
        addChild(node)
        ambienceNode = node
    }

    func playSound(_ fileName: String) {
        run(SKAction.playSoundFileNamed(fileName, waitForCompletion: false))
    }

    func playThrottledSound(_ fileName: String, lastPlayed: TimeInterval, interval: TimeInterval) -> TimeInterval {
        guard elapsed - lastPlayed >= interval else { return lastPlayed }
        playSound(fileName)
        return elapsed
    }

    func enemyTextureName(for kind: EnemyKind) -> String {
        kind.textureName
    }
}
