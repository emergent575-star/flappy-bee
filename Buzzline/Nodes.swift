import SpriteKit
import UIKit

/// A row of identical, seamlessly tiling sprites that scrolls left forever.
final class ScrollStrip: SKNode {
    private var tiles: [SKSpriteNode] = []
    private let tileWidth: CGFloat
    let speedFactor: CGFloat

    init(texture: SKTexture, tileSize: CGSize, cover width: CGFloat, speedFactor: CGFloat) {
        tileWidth = tileSize.width
        self.speedFactor = speedFactor
        super.init()
        let count = Int(ceil(width / tileWidth)) + 1
        for i in 0..<count {
            let tile = SKSpriteNode(texture: texture, size: tileSize)
            tile.anchorPoint = .zero
            tile.position = CGPoint(x: CGFloat(i) * tileWidth, y: 0)
            addChild(tile)
            tiles.append(tile)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func scroll(by dx: CGFloat) {
        let total = tileWidth * CGFloat(tiles.count)
        for t in tiles {
            t.position.x -= dx * speedFactor
            if t.position.x <= -tileWidth { t.position.x += total }
        }
    }
}

/// A pair of crystal columns with a gap between them.
final class ColumnPair: SKNode {
    static let bodyWidth: CGFloat = 62
    static let capSize = CGSize(width: 76, height: 30)

    let gapBottom: CGFloat
    let gapTop: CGFloat
    var scored = false

    init(gapCenter: CGFloat, gap: CGFloat, body: SKTexture, cap: SKTexture) {
        gapBottom = gapCenter - gap / 2
        gapTop = gapCenter + gap / 2
        super.init()
        let capH = ColumnPair.capSize.height
        let tall: CGFloat = 1400

        let lowerBody = SKSpriteNode(texture: body, size: CGSize(width: ColumnPair.bodyWidth, height: tall))
        lowerBody.anchorPoint = CGPoint(x: 0.5, y: 1)
        lowerBody.position = CGPoint(x: 0, y: gapBottom - capH + 1)
        addChild(lowerBody)

        let lowerCap = SKSpriteNode(texture: cap, size: ColumnPair.capSize)
        lowerCap.position = CGPoint(x: 0, y: gapBottom - capH / 2)
        addChild(lowerCap)

        let upperBody = SKSpriteNode(texture: body, size: CGSize(width: ColumnPair.bodyWidth, height: tall))
        upperBody.anchorPoint = CGPoint(x: 0.5, y: 0)
        upperBody.position = CGPoint(x: 0, y: gapTop + capH - 1)
        addChild(upperBody)

        let upperCap = SKSpriteNode(texture: cap, size: ColumnPair.capSize)
        upperCap.position = CGPoint(x: 0, y: gapTop + capH / 2)
        upperCap.yScale = -1
        addChild(upperCap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Columns extend far past the top of the screen, so flying over them doesn't work.
    func collides(center c: CGPoint, radius r: CGFloat) -> Bool {
        let x = position.x
        let capW = ColumnPair.capSize.width, capH = ColumnPair.capSize.height
        let bw = ColumnPair.bodyWidth
        let rects = [
            CGRect(x: x - capW / 2, y: gapBottom - capH, width: capW, height: capH),
            CGRect(x: x - bw / 2, y: -3000, width: bw, height: gapBottom - capH + 3000),
            CGRect(x: x - capW / 2, y: gapTop, width: capW, height: capH),
            CGRect(x: x - bw / 2, y: gapTop + capH, width: bw, height: 5000),
        ]
        return rects.contains { rect in
            let nx = min(max(c.x, rect.minX), rect.maxX)
            let ny = min(max(c.y, rect.minY), rect.maxY)
            let dx = c.x - nx, dy = c.y - ny
            return dx * dx + dy * dy < r * r
        }
    }
}

/// Chunky outlined text with a drop shadow.
final class OutlinedLabel: SKNode {
    private let main = SKLabelNode()
    private let shadow = SKLabelNode()
    private let fontSize: CGFloat
    private let fill: UIColor
    private let stroke: UIColor

    var text: String {
        didSet { if text != oldValue { refresh() } }
    }

    var alignment: SKLabelHorizontalAlignmentMode = .center {
        didSet { main.horizontalAlignmentMode = alignment; shadow.horizontalAlignmentMode = alignment }
    }

    init(_ text: String, size: CGFloat, fill: UIColor = .white, stroke: UIColor = Palette.ink) {
        self.text = text
        self.fontSize = size
        self.fill = fill
        self.stroke = stroke
        super.init()
        for l in [shadow, main] {
            l.horizontalAlignmentMode = .center
            l.verticalAlignmentMode = .center
            addChild(l)
        }
        shadow.position = CGPoint(x: 0, y: -max(2, size * 0.07))
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func refresh() {
        let font = UIFont(name: "AvenirNext-Heavy", size: fontSize) ?? .systemFont(ofSize: fontSize, weight: .black)
        let kern = fontSize * 0.03
        main.attributedText = NSAttributedString(string: text, attributes: [
            .font: font, .foregroundColor: fill, .strokeColor: stroke, .strokeWidth: -7.0, .kern: kern,
        ])
        shadow.attributedText = NSAttributedString(string: text, attributes: [
            .font: font, .foregroundColor: stroke, .strokeColor: stroke, .strokeWidth: -7.0, .kern: kern,
        ])
    }
}

func plainLabel(_ text: String, size: CGFloat, color: UIColor) -> SKLabelNode {
    let l = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    l.text = text
    l.fontSize = size
    l.fontColor = color
    l.verticalAlignmentMode = .center
    return l
}
