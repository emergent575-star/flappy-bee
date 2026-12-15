import SpriteKit
import UIKit

final class GameScene: SKScene {

    private enum State { case ready, playing, dying, over }

    // MARK: - Tuning (points and seconds)

    private let gravity: CGFloat = -1650
    private let flapVelocity: CGFloat = 470
    private let maxFallSpeed: CGFloat = -820
    private let scrollSpeed: CGFloat = 165
    private let columnSpacing: CGFloat = 235
    private let gapHeight: CGFloat = 168
    private let groundTop: CGFloat = 120
    private let beeRadius: CGFloat = 14

    // MARK: - State

    private var state: State = .ready
    private var velocity: CGFloat = 0
    private var timeSinceFlap: TimeInterval = 10
    private var lastUpdate: TimeInterval = 0
    private var clock: TimeInterval = 0
    private var score = 0
    private static let bestKey = "buzzline.best"
    private var best = UserDefaults.standard.integer(forKey: GameScene.bestKey)
    private var isNewBest = false
    private var previousBest = 0
    private var built = false

    // MARK: - Nodes

    private let world = SKNode()
    private let hud = SKNode()
    private let columnLayer = SKNode()
    private var farHills: ScrollStrip!
    private var nearHills: ScrollStrip!
    private var ground: ScrollStrip!
    private var clouds: [SKSpriteNode] = []
    private var columns: [ColumnPair] = []
    private let bee = SKSpriteNode()
    private let scoreLabel = OutlinedLabel("0", size: 68)
    private let titleNode = SKNode()
    private let bestOnTitle = OutlinedLabel("", size: 22, fill: Palette.cream)
    private var gameOverNode: SKNode?
    private var playButton: SKSpriteNode?
    private let flash = SKSpriteNode(color: .white, size: .zero)

    // MARK: - Assets

    private var columnBody: SKTexture!
    private var columnCap: SKTexture!
    private var pollenTexture: SKTexture!

    private lazy var sounds = SoundBank.shared
    private let flapHaptic = UIImpactFeedbackGenerator(style: .light)
    private let hitHaptic = UIImpactFeedbackGenerator(style: .heavy)
    private let tickHaptic = UISelectionFeedbackGenerator()

    private var beeHome: CGPoint { CGPoint(x: (size.width * 0.3).rounded(), y: (size.height * 0.56).rounded()) }

    // MARK: - Setup

    override func didMove(to view: SKView) {
        guard !built else { return }
        built = true
        backgroundColor = UIColor(red: 0.11, green: 0.09, blue: 0.30, alpha: 1)
        addChild(world)
        addChild(hud)
        hud.zPosition = 100

        columnBody = Art.columnBody(width: ColumnPair.bodyWidth)
        columnCap = Art.columnCap(size: ColumnPair.capSize)
        pollenTexture = Art.pollen()

        buildBackground()
        columnLayer.zPosition = 0
        world.addChild(columnLayer)
        buildGround()
        buildBee()
        buildHUD()
        enterReady()
        startScreenshotModeIfRequested()
    }

    // MARK: - Screenshot mode (launch with `-shot title|play|over`, used by CI)

    private var autopilot = false

    private func startScreenshotModeIfRequested() {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-shot"), i + 1 < args.count else { return }
        switch args[i + 1] {
        case "play":
            run(.sequence([.wait(forDuration: 0.5), .run { [weak self] in
                self?.autopilot = true
                self?.startGame()
            }]))
        case "over":
            if best < 31 { best = 31 }
            run(.sequence([.wait(forDuration: 0.3), .run { [weak self] in
                guard let self else { return }
                self.startGame()
                self.score = 23
                self.scoreLabel.text = "23"
            }]))
        default:
            break
        }
    }

    /// Flaps whenever the bee drops below the next gap's centre.
    private func runAutopilot() {
        guard autopilot, state == .playing, velocity < 0 else { return }
        let next = columns.first { $0.position.x + ColumnPair.capSize.width / 2 > bee.position.x - beeRadius }
        let target = next.map { ($0.gapTop + $0.gapBottom) / 2 - 18 } ?? size.height * 0.55
        if bee.position.y < target { flap() }
    }

    private func buildBackground() {
        // Slightly wider than the screen so a screen shake never shows an edge.
        let skySize = CGSize(width: size.width + 40, height: size.height + 40)
        let sky = SKSpriteNode(texture: Art.sky(size: skySize), size: skySize)
        sky.anchorPoint = .zero
        sky.position = CGPoint(x: -20, y: -20)
        sky.zPosition = -100
        world.addChild(sky)

        let cloudTexture = Art.cloud()
        let layout: [(x: CGFloat, y: CGFloat, s: CGFloat, flip: Bool)] = [
            (0.15, 0.80, 1.0, false), (0.62, 0.70, 0.75, true), (0.95, 0.88, 0.85, false), (1.35, 0.62, 0.6, true),
        ]
        for c in layout {
            let cloud = SKSpriteNode(texture: cloudTexture, size: CGSize(width: 190, height: 84))
            cloud.position = CGPoint(x: size.width * c.x, y: size.height * c.y)
            cloud.setScale(c.s)
            if c.flip { cloud.xScale = -c.s }
            cloud.alpha = 0.8
            cloud.zPosition = -90
            world.addChild(cloud)
            clouds.append(cloud)
        }

        let w = Art.hillTileWidth
        farHills = ScrollStrip(texture: Art.farHills(), tileSize: CGSize(width: w, height: 320),
                               cover: size.width + 40, speedFactor: 0.12)
        farHills.position = CGPoint(x: -20, y: groundTop - 12)
        farHills.zPosition = -80
        world.addChild(farHills)

        nearHills = ScrollStrip(texture: Art.nearHills(), tileSize: CGSize(width: w, height: 240),
                                cover: size.width + 40, speedFactor: 0.32)
        nearHills.position = CGPoint(x: -20, y: groundTop - 12)
        nearHills.zPosition = -70
        world.addChild(nearHills)
    }

    private func buildGround() {
        ground = ScrollStrip(texture: Art.ground(height: groundTop + 20),
                             tileSize: CGSize(width: Art.groundTileWidth, height: groundTop + 20),
                             cover: size.width + 40, speedFactor: 1)
        ground.position = CGPoint(x: -20, y: -20)
        ground.zPosition = 10
        world.addChild(ground)
    }

    private func buildBee() {
        let frames = Art.beeFrames()
        bee.texture = frames[1]
        bee.size = Art.beeCanvas
        bee.anchorPoint = CGPoint(x: Art.beeCenter.x / Art.beeCanvas.width,
                                  y: 1 - Art.beeCenter.y / Art.beeCanvas.height)
        bee.zPosition = 20
        bee.run(.repeatForever(.animate(with: [frames[0], frames[1], frames[2], frames[1]], timePerFrame: 0.05)),
                withKey: "wings")
        world.addChild(bee)
    }

    private func buildHUD() {
        scoreLabel.position = CGPoint(x: size.width / 2, y: size.height - 140)
        scoreLabel.alpha = 0
        hud.addChild(scoreLabel)

        let title = OutlinedLabel("BUZZLINE", size: 62, fill: Palette.amber)
        title.position = CGPoint(x: size.width / 2, y: size.height * 0.77)
        title.run(.repeatForever(.sequence([
            SKAction.moveBy(x: 0, y: 6, duration: 0.9).easedInOut(),
            SKAction.moveBy(x: 0, y: -6, duration: 0.9).easedInOut(),
        ])))
        titleNode.addChild(title)

        let tagline = OutlinedLabel("a sunset flight", size: 20, fill: Palette.cream)
        tagline.position = CGPoint(x: size.width / 2, y: size.height * 0.77 - 50)
        titleNode.addChild(tagline)

        let hint = SKNode()
        hint.position = CGPoint(x: size.width / 2, y: size.height * 0.36)
        let ring = SKSpriteNode(texture: Art.ring(diameter: 64), size: CGSize(width: 64, height: 64))
        ring.run(.repeatForever(.sequence([
            .group([.scale(to: 1.25, duration: 0.7), .fadeAlpha(to: 0.1, duration: 0.7)]),
            .group([.scale(to: 0.85, duration: 0), .fadeAlpha(to: 1, duration: 0)]),
        ])))
        hint.addChild(ring)
        let tap = OutlinedLabel("TAP", size: 22)
        hint.addChild(tap)
        let toFly = OutlinedLabel("tap to flap your wings", size: 20, fill: Palette.cream)
        toFly.position = CGPoint(x: 0, y: -62)
        hint.addChild(toFly)
        titleNode.addChild(hint)

        bestOnTitle.position = CGPoint(x: size.width / 2, y: size.height * 0.36 - 100)
        titleNode.addChild(bestOnTitle)
        hud.addChild(titleNode)

        flash.size = CGSize(width: size.width, height: size.height)
        flash.anchorPoint = .zero
        flash.alpha = 0
        flash.zPosition = 50
        hud.addChild(flash)
    }

    // MARK: - Flow

    private func enterReady() {
        state = .ready
        score = 0
        scoreLabel.text = "0"
        scoreLabel.alpha = 0
        velocity = 0
        bee.position = beeHome
        bee.zRotation = 0
        bee.action(forKey: "wings")?.speed = 1
        bestOnTitle.text = best > 0 ? "BEST  \(best)" : ""
        titleNode.removeAllActions()
        titleNode.alpha = 1
        titleNode.setScale(1)
    }

    private func startGame() {
        state = .playing
        titleNode.run(.fadeOut(withDuration: 0.2))
        scoreLabel.run(.fadeIn(withDuration: 0.2))
        flapHaptic.prepare()
        hitHaptic.prepare()
        flap()
    }

    private func flap() {
        velocity = flapVelocity
        timeSinceFlap = 0
        sounds.play(.flap)
        flapHaptic.impactOccurred(intensity: 0.45)
        emitPollen()
    }

    private func die(hitGround: Bool) {
        state = .dying
        sounds.play(.hit)
        hitHaptic.impactOccurred()
        flash.removeAllActions()
        flash.alpha = 0.9
        flash.run(.fadeOut(withDuration: 0.3))
        shake()
        bee.action(forKey: "wings")?.speed = 0
        if !hitGround {
            velocity = min(velocity, 150)
            run(.sequence([.wait(forDuration: 0.22), .run { [weak self] in self?.sounds.play(.fall) }]))
        }
    }

    private func land() {
        state = .over
        velocity = 0
        bee.run(.rotate(toAngle: -1.45, duration: 0.1, shortestUnitArc: true))
        previousBest = best
        isNewBest = score > best
        if isNewBest {
            best = score
            UserDefaults.standard.set(best, forKey: GameScene.bestKey)
        }
        run(.sequence([.wait(forDuration: 0.45), .run { [weak self] in self?.showGameOver() }]))
    }

    private func restart() {
        let fade = SKSpriteNode(color: .black, size: size)
        fade.anchorPoint = .zero
        fade.alpha = 0
        fade.zPosition = 200
        hud.addChild(fade)
        fade.run(.sequence([
            .fadeIn(withDuration: 0.18),
            .run { [weak self] in self?.resetWorld() },
            .fadeOut(withDuration: 0.25),
            .removeFromParent(),
        ]))
    }

    private func resetWorld() {
        gameOverNode?.removeFromParent()
        gameOverNode = nil
        playButton = nil
        columns.forEach { $0.removeFromParent() }
        columns.removeAll()
        bee.removeAction(forKey: "pollen")
        enterReady()
    }

    // MARK: - Input

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let point = touch.location(in: self)
        switch state {
        case .ready:
            startGame()
        case .playing:
            flap()
        case .dying:
            break
        case .over:
            guard let button = playButton, button.alpha > 0.99, button.contains(point) else { return }
            button.alpha = 0.98   // debounce
            tickHaptic.selectionChanged()
            button.run(.sequence([
                .scale(to: 0.9, duration: 0.06),
                .scale(to: 1.0, duration: 0.08),
                .run { [weak self] in self?.restart() },
            ]))
        }
    }

    // MARK: - Loop

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdate == 0 ? 1.0 / 60 : min(1.0 / 30, currentTime - lastUpdate)
        lastUpdate = currentTime
        clock += dt
        let d = CGFloat(dt)

        switch state {
        case .ready:
            scrollWorld(d)
            bee.position.y = beeHome.y + sin(CGFloat(clock) * 5.5) * 9
        case .playing:
            runAutopilot()
            scrollWorld(d)
            updateColumns(d)
            stepBee(d)
            if state == .playing, columns.contains(where: { $0.collides(center: bee.position, radius: beeRadius) }) {
                die(hitGround: false)
            }
        case .dying:
            stepBee(d)
        case .over:
            break
        }

        for cloud in clouds {
            cloud.position.x -= 6 * d
            if cloud.position.x < -120 { cloud.position.x += size.width + 240 }
        }
    }

    private func scrollWorld(_ d: CGFloat) {
        let dx = scrollSpeed * d
        farHills.scroll(by: dx)
        nearHills.scroll(by: dx)
        ground.scroll(by: dx)
    }

    private func stepBee(_ d: CGFloat) {
        velocity = max(maxFallSpeed, velocity + gravity * d)
        bee.position.y += velocity * d
        timeSinceFlap += Double(d)

        if bee.position.y > size.height + 40 {
            bee.position.y = size.height + 40
            velocity = min(velocity, 0)
        }

        // Tilt up right after a flap, then nose-dive as speed builds.
        if state == .playing && timeSinceFlap < 0.38 {
            bee.zRotation += (0.42 - bee.zRotation) * min(1, 20 * d)
        } else {
            bee.zRotation = max(-1.45, bee.zRotation - 4.6 * d)
        }
        if state == .playing {
            bee.action(forKey: "wings")?.speed = bee.zRotation < -1.0 ? 0.35 : 1
        }

        if bee.position.y - beeRadius <= groundTop {
            bee.position.y = groundTop + beeRadius
            if state == .playing { die(hitGround: true) }
            land()
        }
    }

    private func updateColumns(_ d: CGFloat) {
        let dx = scrollSpeed * d
        for c in columns { c.position.x -= dx }

        if let first = columns.first, first.position.x < -ColumnPair.capSize.width {
            first.removeFromParent()
            columns.removeFirst()
        }

        var spawnX: CGFloat?
        if let last = columns.last {
            if last.position.x <= size.width + ColumnPair.capSize.width - columnSpacing {
                spawnX = last.position.x + columnSpacing
            }
        } else {
            spawnX = size.width + 200
        }
        if let x = spawnX {
            let lo = groundTop + 70 + gapHeight / 2
            let hi = size.height - 150 - gapHeight / 2
            var y = CGFloat.random(in: lo...hi)
            if let prev = columns.last {
                let mid = (prev.gapTop + prev.gapBottom) / 2
                y = min(max(y, mid - 250), mid + 250)
            }
            let pair = ColumnPair(gapCenter: y.rounded(), gap: gapHeight, body: columnBody, cap: columnCap)
            pair.position = CGPoint(x: x, y: 0)
            columnLayer.addChild(pair)
            columns.append(pair)
        }

        for c in columns where !c.scored && c.position.x < bee.position.x {
            c.scored = true
            score += 1
            scoreLabel.text = "\(score)"
            scoreLabel.removeAction(forKey: "pop")
            scoreLabel.setScale(1)
            scoreLabel.run(.sequence([.scale(to: 1.22, duration: 0.06), .scale(to: 1, duration: 0.12)]), withKey: "pop")
            sounds.play(.point)
        }
    }

    // MARK: - Effects

    private func emitPollen() {
        for _ in 0..<5 {
            let p = SKSpriteNode(texture: pollenTexture)
            let s = CGFloat.random(in: 5...9)
            p.size = CGSize(width: s, height: s)
            p.position = CGPoint(x: bee.position.x - 16 + .random(in: -4...4),
                                 y: bee.position.y - 4 + .random(in: -6...6))
            p.zPosition = 19
            world.addChild(p)
            let t = TimeInterval.random(in: 0.35...0.6)
            p.run(.sequence([
                .group([
                    .moveBy(x: -.random(in: 25...60), y: -.random(in: 5...35), duration: t),
                    .fadeOut(withDuration: t),
                    .scale(to: 0.3, duration: t),
                ]),
                .removeFromParent(),
            ]))
        }
    }

    private func shake() {
        let offsets: [CGFloat] = [9, -8, 6, -5, 3, -2, 0]
        world.run(.sequence(offsets.enumerated().map { i, o -> SKAction in
            SKAction.move(to: CGPoint(x: o, y: i.isMultiple(of: 2) ? -o * 0.5 : o * 0.5), duration: 0.035)
        }))
    }

    // MARK: - Game over

    private func showGameOver() {
        let node = SKNode()
        node.zPosition = 120
        hud.addChild(node)
        gameOverNode = node
        scoreLabel.run(.fadeOut(withDuration: 0.15))

        let cx = size.width / 2
        let cy = (size.height * 0.52).rounded()

        let title = OutlinedLabel("GAME OVER", size: 52, fill: Palette.coral)
        title.position = CGPoint(x: cx, y: cy + 175)
        title.alpha = 0
        title.setScale(0.6)
        node.addChild(title)
        title.run(.group([
            .fadeIn(withDuration: 0.15),
            .sequence([.scale(to: 1.12, duration: 0.15), .scale(to: 1.0, duration: 0.1)]),
        ]))

        let panelSize = CGSize(width: 300, height: 190)
        let panel = SKSpriteNode(texture: Art.panel(size: panelSize), size: panelSize)
        panel.position = CGPoint(x: cx, y: -panelSize.height)
        node.addChild(panel)

        let medalCaption = plainLabel("MEDAL", size: 16, color: Palette.amberDark)
        medalCaption.position = CGPoint(x: -82, y: 60)
        panel.addChild(medalCaption)

        let tier = MedalTier.forScore(score)
        let emptySlot = SKSpriteNode(texture: Art.medal(.none), size: CGSize(width: 72, height: 72))
        emptySlot.position = CGPoint(x: -82, y: -12)
        panel.addChild(emptySlot)

        let scoreCaption = plainLabel("SCORE", size: 16, color: Palette.amberDark)
        scoreCaption.horizontalAlignmentMode = .right
        scoreCaption.position = CGPoint(x: 124, y: 60)
        panel.addChild(scoreCaption)

        let scoreValue = OutlinedLabel("0", size: 36)
        scoreValue.alignment = .right
        scoreValue.position = CGPoint(x: 124, y: 28)
        panel.addChild(scoreValue)

        let bestCaption = plainLabel("BEST", size: 16, color: Palette.amberDark)
        bestCaption.horizontalAlignmentMode = .right
        bestCaption.position = CGPoint(x: 124, y: -16)
        panel.addChild(bestCaption)

        let bestValue = OutlinedLabel("\(previousBest)", size: 36)
        bestValue.alignment = .right
        bestValue.position = CGPoint(x: 124, y: -50)
        panel.addChild(bestValue)

        let finalScore = score
        let newBest = isNewBest
        let countTime: TimeInterval = finalScore == 0 ? 0.01 : min(1.0, 0.25 + Double(finalScore) * 0.03)

        panel.run(.sequence([
            .wait(forDuration: 0.3),
            .run { [weak self] in self?.sounds.play(.swoosh) },
            .move(to: CGPoint(x: cx, y: cy), duration: 0.35).easedOut(),
            .customAction(withDuration: countTime) { _, elapsed in
                let t = min(1, Double(elapsed) / countTime)
                scoreValue.text = "\(Int((Double(finalScore) * t).rounded()))"
            },
            .run { [weak self] in
                guard let self else { return }
                scoreValue.text = "\(finalScore)"
                if newBest {
                    bestValue.text = "\(finalScore)"
                    let badge = SKSpriteNode(texture: Art.badge(size: CGSize(width: 46, height: 22), color: Palette.coral), size: CGSize(width: 46, height: 22))
                    badge.position = CGPoint(x: 52, y: -16)
                    let label = plainLabel("NEW", size: 13, color: .white)
                    badge.addChild(label)
                    badge.setScale(0)
                    panel.addChild(badge)
                    badge.run(.sequence([.scale(to: 1.25, duration: 0.12), .scale(to: 1, duration: 0.08)]))
                }
                if tier != .none {
                    let medal = SKSpriteNode(texture: Art.medal(tier), size: CGSize(width: 72, height: 72))
                    medal.position = emptySlot.position
                    medal.setScale(0)
                    panel.addChild(medal)
                    medal.run(.sequence([.scale(to: 1.2, duration: 0.14), .scale(to: 1, duration: 0.1)]))
                    medal.run(.repeatForever(.sequence([
                        .rotate(toAngle: 0.08, duration: 0.8).easedInOut(),
                        .rotate(toAngle: -0.08, duration: 0.8).easedInOut(),
                    ])))
                    self.sounds.play(.point)
                }
                self.showPlayButton(at: CGPoint(x: cx, y: cy - 165), in: node)
            },
        ]))
    }

    private func showPlayButton(at point: CGPoint, in parent: SKNode) {
        let buttonSize = CGSize(width: 170, height: 62)
        let button = SKSpriteNode(texture: Art.button(size: buttonSize), size: buttonSize)
        button.position = point
        button.alpha = 0
        let label = OutlinedLabel("PLAY", size: 28)
        label.position = CGPoint(x: 0, y: 2)
        button.addChild(label)
        parent.addChild(button)
        playButton = button
        button.setScale(0.7)
        button.run(.group([
            .fadeIn(withDuration: 0.2),
            .sequence([.scale(to: 1.08, duration: 0.15), .scale(to: 1, duration: 0.1)]),
        ]))
    }
}

private extension SKAction {
    func easedOut() -> SKAction { timingMode = .easeOut; return self }
    func easedInOut() -> SKAction { timingMode = .easeInEaseOut; return self }
}
