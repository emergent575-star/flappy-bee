import UIKit
import SpriteKit

/// Every graphic in the game is drawn in code with Core Graphics at the device's
/// native scale, so it stays crisp on every Retina screen with no image assets.

enum Palette {
    static let ink       = UIColor(red: 0.20, green: 0.10, blue: 0.16, alpha: 1)
    static let amber     = UIColor(red: 1.00, green: 0.78, blue: 0.22, alpha: 1)
    static let amberDark = UIColor(red: 0.84, green: 0.50, blue: 0.10, alpha: 1)
    static let cream     = UIColor(red: 1.00, green: 0.96, blue: 0.88, alpha: 1)
    static let coral     = UIColor(red: 1.00, green: 0.42, blue: 0.40, alpha: 1)
}

private func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> UIColor {
    UIColor(red: r, green: g, blue: b, alpha: a)
}

/// Deterministic random numbers so the scenery looks the same every launch.
struct SeededRandom {
    var state: UInt64
    mutating func next() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat((state >> 33) % 1_000_000) / 1_000_000
    }
}

enum MedalTier: Int { case none, bronze, silver, gold, platinum
    static func forScore(_ s: Int) -> MedalTier {
        switch s {
        case 40...: return .platinum
        case 30...: return .gold
        case 20...: return .silver
        case 10...: return .bronze
        default: return .none
        }
    }
}

enum Art {

    // MARK: - Helpers

    static func render(_ size: CGSize, _ draw: (CGContext) -> Void) -> SKTexture {
        // Plain 8-bit sRGB. The default "preferred" format can be wide-colour /
        // extended-range on newer iPhones, which SpriteKit textures don't handle.
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        format.preferredRange = .standard
        let image = UIGraphicsImageRenderer(size: size, format: format).image { draw($0.cgContext) }
        return SKTexture(image: image)
    }

    static func linear(_ ctx: CGContext, _ colors: [UIColor], _ locations: [CGFloat], from: CGPoint, to: CGPoint) {
        guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                 colors: colors.map { $0.cgColor } as CFArray,
                                 locations: locations) else { return }
        ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    static func radial(_ ctx: CGContext, _ colors: [UIColor], center: CGPoint, radius: CGFloat) {
        guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                 colors: colors.map { $0.cgColor } as CFArray,
                                 locations: nil) else { return }
        ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
    }

    private static func chamferedRect(_ r: CGRect, cut: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: r.minX + cut, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - cut, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + cut))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - cut))
        p.addLine(to: CGPoint(x: r.maxX - cut, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + cut, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - cut))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + cut))
        p.closeSubpath()
        return p
    }

    // MARK: - Sky

    static func sky(size: CGSize) -> SKTexture {
        render(size) { ctx in
            linear(ctx,
                   [rgb(0.11, 0.09, 0.30), rgb(0.34, 0.19, 0.52), rgb(0.80, 0.37, 0.55), rgb(1.0, 0.60, 0.47), rgb(1.0, 0.83, 0.60)],
                   [0, 0.36, 0.62, 0.80, 1],
                   from: .zero, to: CGPoint(x: 0, y: size.height))

            var rng = SeededRandom(state: 7)
            let starBand = size.height * 0.42
            for _ in 0..<70 {
                let x = rng.next() * size.width
                let y = rng.next() * starBand
                let r = 0.5 + rng.next() * 1.3
                let a = (1 - y / starBand) * (0.35 + 0.65 * rng.next())
                ctx.setFillColor(UIColor(white: 1, alpha: a).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            }

            let sun = CGPoint(x: size.width * 0.68, y: size.height * 0.69)
            radial(ctx, [rgb(1, 0.92, 0.72, 0.6), rgb(1, 0.70, 0.50, 0)], center: sun, radius: 200)
            ctx.setFillColor(rgb(1, 0.94, 0.74).cgColor)
            ctx.fillEllipse(in: CGRect(x: sun.x - 56, y: sun.y - 56, width: 112, height: 112))
        }
    }

    static func cloud() -> SKTexture {
        render(CGSize(width: 190, height: 84)) { ctx in
            let path = CGMutablePath()
            let puffs: [(CGFloat, CGFloat, CGFloat)] = [(34, 54, 22), (66, 42, 29), (104, 36, 33), (140, 48, 26), (166, 58, 18)]
            for (x, y, r) in puffs { path.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
            path.addRoundedRect(in: CGRect(x: 30, y: 52, width: 140, height: 24), cornerWidth: 12, cornerHeight: 12)
            ctx.addPath(path)
            ctx.clip()
            linear(ctx, [rgb(1, 0.97, 0.96), rgb(1, 0.80, 0.86), rgb(0.86, 0.66, 0.84)], [0, 0.6, 1],
                   from: CGPoint(x: 0, y: 8), to: CGPoint(x: 0, y: 78))
        }
    }

    // MARK: - Hills (tileable, width 512)

    static let hillTileWidth: CGFloat = 512

    static func hills(height: CGFloat, base: CGFloat,
                      waves: [(amp: CGFloat, freq: Int, phase: CGFloat)],
                      fill: UIColor, rim: UIColor, trees: Int, seed: UInt64) -> SKTexture {
        let w = hillTileWidth
        func h(_ x: CGFloat) -> CGFloat {
            waves.reduce(base) { $0 + $1.amp * sin(2 * .pi * CGFloat($1.freq) * x / w + $1.phase) }
        }
        return render(CGSize(width: w, height: height)) { ctx in
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: height))
            for x in stride(from: CGFloat(0), through: w, by: 2) {
                path.addLine(to: CGPoint(x: x, y: height - h(x)))
            }
            path.addLine(to: CGPoint(x: w, y: height))
            path.closeSubpath()

            // Pine silhouettes, drawn wrapped so the tile repeats seamlessly.
            var rng = SeededRandom(state: seed)
            for _ in 0..<trees {
                let x = rng.next() * w
                let th = 22 + rng.next() * 22
                let tw = th * 0.5
                for ox in [-w, 0, w] {
                    let cx = x + ox
                    let baseY = height - h(x) + 6
                    path.move(to: CGPoint(x: cx, y: baseY - th))
                    path.addLine(to: CGPoint(x: cx + tw / 2, y: baseY))
                    path.addLine(to: CGPoint(x: cx - tw / 2, y: baseY))
                    path.closeSubpath()
                }
            }
            ctx.addPath(path)
            ctx.setFillColor(fill.cgColor)
            ctx.fillPath()

            // Sunlit rim along the ridge line.
            let ridge = CGMutablePath()
            ridge.move(to: CGPoint(x: 0, y: height - h(0) + 1.5))
            for x in stride(from: CGFloat(2), through: w, by: 2) {
                ridge.addLine(to: CGPoint(x: x, y: height - h(x) + 1.5))
            }
            ctx.addPath(ridge)
            ctx.setStrokeColor(rim.cgColor)
            ctx.setLineWidth(3)
            ctx.strokePath()
        }
    }

    static func farHills() -> SKTexture {
        hills(height: 320, base: 190,
              waves: [(40, 2, 0.5), (18, 5, 1.3), (7, 11, 2.0)],
              fill: rgb(0.55, 0.32, 0.56), rim: rgb(1, 0.70, 0.62, 0.45), trees: 0, seed: 1)
    }

    static func nearHills() -> SKTexture {
        hills(height: 240, base: 100,
              waves: [(26, 3, 2.1), (12, 7, 0.4), (5, 13, 1.0)],
              fill: rgb(0.30, 0.16, 0.37), rim: rgb(1, 0.58, 0.55, 0.35), trees: 16, seed: 42)
    }

    // MARK: - Ground: honeycomb with a waxy rim (tileable, width 336)

    static let groundTileWidth: CGFloat = 336

    static func ground(height: CGFloat) -> SKTexture {
        let w = groundTileWidth
        let band: CGFloat = 20
        return render(CGSize(width: w, height: height)) { ctx in
            // Honey body
            let body = CGRect(x: 0, y: band, width: w, height: height - band)
            ctx.saveGState()
            ctx.clip(to: body)
            linear(ctx, [rgb(1.0, 0.76, 0.26), rgb(0.86, 0.50, 0.14)], [0, 1],
                   from: CGPoint(x: 0, y: band), to: CGPoint(x: 0, y: height))

            // Flat-top hexagons. Horizontal pitch 21 divides 336 evenly (16 columns).
            let r: CGFloat = 14
            let dy = r * sqrt(3)
            for col in -1...17 {
                let cx = CGFloat(col) * 1.5 * r
                let yOff: CGFloat = col.isMultiple(of: 2) ? 0 : dy / 2
                for row in -1...Int(height / dy) + 1 {
                    let cy = band + 6 + CGFloat(row) * dy + yOff
                    let hex = CGMutablePath()
                    for k in 0..<6 {
                        let a = CGFloat(k) * .pi / 3
                        let pt = CGPoint(x: cx + (r - 1.5) * cos(a), y: cy + (r - 1.5) * sin(a))
                        k == 0 ? hex.move(to: pt) : hex.addLine(to: pt)
                    }
                    hex.closeSubpath()
                    ctx.addPath(hex)
                    ctx.setStrokeColor(rgb(0.66, 0.34, 0.06, 0.55).cgColor)
                    ctx.setLineWidth(2.5)
                    ctx.strokePath()
                    ctx.setFillColor(UIColor(white: 1, alpha: 0.16).cgColor)
                    ctx.fillEllipse(in: CGRect(x: cx - 7, y: cy - 8, width: 7, height: 4))
                }
            }
            // Shadow under the rim
            linear(ctx, [rgb(0.4, 0.15, 0.05, 0.35), rgb(0.4, 0.15, 0.05, 0)], [0, 1],
                   from: CGPoint(x: 0, y: band), to: CGPoint(x: 0, y: band + 14))
            ctx.restoreGState()

            // Wax rim with moving diagonal stripes (period 24 divides 336).
            ctx.setFillColor(rgb(0.56, 0.28, 0.12).cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: band))
            ctx.setFillColor(rgb(0.70, 0.38, 0.15).cgColor)
            for i in -1...15 {
                let x0 = CGFloat(i) * 24
                let p = CGMutablePath()
                p.move(to: CGPoint(x: x0, y: 0))
                p.addLine(to: CGPoint(x: x0 + 12, y: 0))
                p.addLine(to: CGPoint(x: x0 + 4, y: band))
                p.addLine(to: CGPoint(x: x0 - 8, y: band))
                p.closeSubpath()
                ctx.addPath(p)
                ctx.fillPath()
            }
            // Honey drips (period 42 divides 336).
            ctx.setFillColor(rgb(0.56, 0.28, 0.12).cgColor)
            for i in -1...8 {
                let x = CGFloat(i) * 42 + 14
                let len: CGFloat = i.isMultiple(of: 2) ? 9 : 5
                ctx.fill(CGRect(x: x - 4, y: band - 1, width: 8, height: len))
                ctx.fillEllipse(in: CGRect(x: x - 4, y: band + len - 5, width: 8, height: 9))
            }
            ctx.setFillColor(Palette.ink.cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: 3))
            ctx.setFillColor(UIColor(white: 1, alpha: 0.25).cgColor)
            ctx.fill(CGRect(x: 0, y: 3, width: w, height: 2))
        }
    }

    // MARK: - Crystal columns

    private static let facetLight = rgb(0.64, 0.96, 0.89)
    private static let facetMid   = rgb(0.30, 0.79, 0.77)
    private static let facetDark  = rgb(0.15, 0.54, 0.62)
    private static let facetEdge  = rgb(0.06, 0.23, 0.30)

    /// Thin horizontal slice of the column; stretched vertically at runtime.
    static func columnBody(width: CGFloat) -> SKTexture {
        render(CGSize(width: width, height: 8)) { ctx in
            ctx.setFillColor(facetEdge.cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: 8))
            let inner = width - 4
            ctx.setFillColor(facetLight.cgColor); ctx.fill(CGRect(x: 2, y: 0, width: inner * 0.27, height: 8))
            ctx.setFillColor(facetMid.cgColor);   ctx.fill(CGRect(x: 2 + inner * 0.27, y: 0, width: inner * 0.45, height: 8))
            ctx.setFillColor(facetDark.cgColor);  ctx.fill(CGRect(x: 2 + inner * 0.72, y: 0, width: inner * 0.28, height: 8))
            ctx.setFillColor(UIColor(white: 1, alpha: 0.55).cgColor)
            ctx.fill(CGRect(x: 7, y: 0, width: 3, height: 8))
            ctx.setFillColor(UIColor(white: 1, alpha: 0.18).cgColor)
            ctx.fill(CGRect(x: 2 + inner * 0.27, y: 0, width: 1.5, height: 8))
        }
    }

    static func columnCap(size: CGSize) -> SKTexture {
        render(size) { ctx in
            let outer = CGRect(origin: .zero, size: size).insetBy(dx: 0.5, dy: 0.5)
            ctx.addPath(chamferedRect(outer, cut: 7))
            ctx.setFillColor(facetEdge.cgColor)
            ctx.fillPath()

            let inner = outer.insetBy(dx: 3, dy: 3)
            ctx.saveGState()
            ctx.addPath(chamferedRect(inner, cut: 5))
            ctx.clip()
            let iw = inner.width
            ctx.setFillColor(facetLight.cgColor); ctx.fill(CGRect(x: inner.minX, y: inner.minY, width: iw * 0.27, height: inner.height))
            ctx.setFillColor(facetMid.cgColor);   ctx.fill(CGRect(x: inner.minX + iw * 0.27, y: inner.minY, width: iw * 0.45, height: inner.height))
            ctx.setFillColor(facetDark.cgColor);  ctx.fill(CGRect(x: inner.minX + iw * 0.72, y: inner.minY, width: iw * 0.28, height: inner.height))
            ctx.setFillColor(UIColor(white: 1, alpha: 0.35).cgColor)
            ctx.fill(CGRect(x: inner.minX, y: inner.minY, width: iw, height: 6))
            ctx.setFillColor(UIColor(white: 1, alpha: 0.55).cgColor)
            ctx.fill(CGRect(x: inner.minX + 5, y: inner.minY, width: 3, height: inner.height))
            ctx.setFillColor(UIColor(white: 0, alpha: 0.16).cgColor)
            ctx.fill(CGRect(x: inner.minX, y: inner.maxY - 5, width: iw, height: 5))
            ctx.restoreGState()
        }
    }

    // MARK: - The bee

    static let beeCanvas = CGSize(width: 60, height: 52)
    /// Body centre in UIKit coordinates (top-left origin).
    static let beeCenter = CGPoint(x: 28, y: 30)

    /// Three wing poses: up, middle, down.
    static func beeFrames() -> [SKTexture] {
        let angles: [CGFloat] = [0.75, 0.15, -0.40]
        return angles.map { a in
            render(beeCanvas) { ctx in
                ctx.translateBy(x: beeCenter.x - 26, y: beeCenter.y - 24)
                let ink = Palette.ink.cgColor
                ctx.setLineJoin(.round)
                ctx.setLineCap(.round)

                drawWing(ctx, root: CGPoint(x: 19, y: 13), angle: a + 0.35, alpha: 0.5)

                // Stinger
                let sting = CGMutablePath()
                sting.move(to: CGPoint(x: 1, y: 25))
                sting.addLine(to: CGPoint(x: 9, y: 21))
                sting.addLine(to: CGPoint(x: 9, y: 29))
                sting.closeSubpath()
                ctx.addPath(sting)
                ctx.setFillColor(ink)
                ctx.fillPath()

                // Body
                let body = CGRect(x: 6, y: 9, width: 40, height: 30)
                ctx.saveGState()
                ctx.addEllipse(in: body)
                ctx.clip()
                linear(ctx, [rgb(1, 0.88, 0.38), rgb(0.97, 0.62, 0.12)], [0, 1],
                       from: CGPoint(x: 0, y: 9), to: CGPoint(x: 0, y: 39))
                ctx.setFillColor(ink)
                ctx.fill(CGRect(x: 13, y: 0, width: 5.5, height: 50))
                ctx.fill(CGRect(x: 23, y: 0, width: 5.5, height: 50))
                ctx.setFillColor(UIColor(white: 1, alpha: 0.38).cgColor)
                ctx.fillEllipse(in: CGRect(x: 12, y: 12, width: 20, height: 6))
                ctx.restoreGState()
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(2.2)
                ctx.strokeEllipse(in: body)

                // Cheek
                ctx.setFillColor(rgb(1, 0.42, 0.48, 0.55).cgColor)
                ctx.fillEllipse(in: CGRect(x: 34, y: 27, width: 8, height: 4.5))

                // Eye
                let eye = CGRect(x: 31, y: 13, width: 12, height: 13)
                ctx.setFillColor(UIColor.white.cgColor)
                ctx.fillEllipse(in: eye)
                ctx.setLineWidth(1.6)
                ctx.strokeEllipse(in: eye)
                ctx.setFillColor(ink)
                ctx.fillEllipse(in: CGRect(x: 36, y: 16.5, width: 5, height: 6.5))
                ctx.setFillColor(UIColor.white.cgColor)
                ctx.fillEllipse(in: CGRect(x: 37.3, y: 17.3, width: 2, height: 2))

                // Antenna
                ctx.setLineWidth(1.8)
                ctx.move(to: CGPoint(x: 35, y: 11))
                ctx.addQuadCurve(to: CGPoint(x: 42, y: 1), control: CGPoint(x: 35, y: 3))
                ctx.strokePath()
                ctx.fillEllipse(in: CGRect(x: 40, y: -1, width: 4.5, height: 4.5))

                drawWing(ctx, root: CGPoint(x: 22, y: 12), angle: a, alpha: 0.92)
            }
        }
    }

    private static func drawWing(_ ctx: CGContext, root: CGPoint, angle: CGFloat, alpha: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: root.x, y: root.y)
        ctx.rotate(by: angle)
        let wing = CGRect(x: -19, y: -6.5, width: 21, height: 13)
        ctx.setFillColor(rgb(0.93, 0.97, 1, alpha).cgColor)
        ctx.fillEllipse(in: wing)
        ctx.setStrokeColor(Palette.ink.withAlphaComponent(0.9).cgColor)
        ctx.setLineWidth(1.8)
        ctx.strokeEllipse(in: wing)
        ctx.setStrokeColor(Palette.ink.withAlphaComponent(0.25).cgColor)
        ctx.setLineWidth(1)
        ctx.move(to: CGPoint(x: 0, y: 0)); ctx.addLine(to: CGPoint(x: -13, y: -1))
        ctx.strokePath()
        ctx.restoreGState()
    }

    static func pollen() -> SKTexture {
        render(CGSize(width: 8, height: 8)) { ctx in
            radial(ctx, [rgb(1, 0.97, 0.7), rgb(1, 0.82, 0.3, 0)], center: CGPoint(x: 4, y: 4), radius: 4)
        }
    }

    // MARK: - UI

    static func panel(size: CGSize) -> SKTexture {
        render(size) { ctx in
            let outer = CGRect(origin: .zero, size: size)
            ctx.addPath(CGPath(roundedRect: outer, cornerWidth: 20, cornerHeight: 20, transform: nil))
            ctx.setFillColor(Palette.ink.cgColor)
            ctx.fillPath()

            let inner = outer.insetBy(dx: 4, dy: 4)
            ctx.saveGState()
            ctx.addPath(CGPath(roundedRect: inner, cornerWidth: 16, cornerHeight: 16, transform: nil))
            ctx.clip()
            linear(ctx, [rgb(1, 0.98, 0.92), rgb(1, 0.90, 0.74)], [0, 1],
                   from: CGPoint(x: 0, y: inner.minY), to: CGPoint(x: 0, y: inner.maxY))
            ctx.restoreGState()

            let trim = outer.insetBy(dx: 11, dy: 11)
            ctx.addPath(CGPath(roundedRect: trim, cornerWidth: 11, cornerHeight: 11, transform: nil))
            ctx.setStrokeColor(Palette.amberDark.withAlphaComponent(0.45).cgColor)
            ctx.setLineWidth(2)
            ctx.setLineDash(phase: 0, lengths: [6, 5])
            ctx.strokePath()
        }
    }

    static func medal(_ tier: MedalTier) -> SKTexture {
        let s: CGFloat = 72
        return render(CGSize(width: s, height: s)) { ctx in
            let c = CGPoint(x: s / 2, y: s / 2)
            guard tier != .none else {
                ctx.setFillColor(UIColor(white: 0, alpha: 0.07).cgColor)
                ctx.fillEllipse(in: CGRect(x: 6, y: 6, width: s - 12, height: s - 12))
                ctx.setStrokeColor(Palette.ink.withAlphaComponent(0.25).cgColor)
                ctx.setLineWidth(2.5)
                ctx.setLineDash(phase: 0, lengths: [5, 5])
                ctx.strokeEllipse(in: CGRect(x: 6, y: 6, width: s - 12, height: s - 12))
                return
            }
            let (light, dark): (UIColor, UIColor) = {
                switch tier {
                case .bronze:   return (rgb(0.92, 0.60, 0.36), rgb(0.62, 0.32, 0.16))
                case .silver:   return (rgb(0.95, 0.96, 0.99), rgb(0.60, 0.64, 0.74))
                case .gold:     return (rgb(1.00, 0.90, 0.40), rgb(0.86, 0.56, 0.08))
                case .platinum: return (rgb(0.86, 1.00, 0.98), rgb(0.42, 0.72, 0.86))
                case .none:     return (.clear, .clear)
                }
            }()
            ctx.setFillColor(Palette.ink.cgColor)
            ctx.fillEllipse(in: CGRect(x: 2, y: 2, width: s - 4, height: s - 4))
            ctx.saveGState()
            ctx.addEllipse(in: CGRect(x: 6, y: 6, width: s - 12, height: s - 12))
            ctx.clip()
            linear(ctx, [light, dark], [0, 1], from: CGPoint(x: 0, y: 6), to: CGPoint(x: 0, y: s - 6))
            ctx.restoreGState()
            ctx.setStrokeColor(UIColor(white: 1, alpha: 0.5).cgColor)
            ctx.setLineWidth(2)
            ctx.strokeEllipse(in: CGRect(x: 12, y: 12, width: s - 24, height: s - 24))

            // Star
            let star = CGMutablePath()
            for i in 0..<10 {
                let r: CGFloat = i.isMultiple(of: 2) ? 17 : 7.5
                let a = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5
                let p = CGPoint(x: c.x + r * cos(a), y: c.y + 1 + r * sin(a))
                i == 0 ? star.move(to: p) : star.addLine(to: p)
            }
            star.closeSubpath()
            ctx.addPath(star)
            ctx.setFillColor(UIColor(white: 1, alpha: 0.85).cgColor)
            ctx.setStrokeColor(dark.cgColor)
            ctx.setLineWidth(2)
            ctx.setLineJoin(.round)
            ctx.drawPath(using: .fillStroke)

            ctx.setFillColor(UIColor(white: 1, alpha: 0.7).cgColor)
            ctx.fillEllipse(in: CGRect(x: 17, y: 13, width: 9, height: 5))
        }
    }

    static func button(size: CGSize) -> SKTexture {
        render(size) { ctx in
            let outer = CGRect(origin: .zero, size: size)
            let r = size.height / 2
            ctx.addPath(CGPath(roundedRect: outer, cornerWidth: r, cornerHeight: r, transform: nil))
            ctx.setFillColor(Palette.ink.cgColor)
            ctx.fillPath()
            let inner = outer.insetBy(dx: 4, dy: 4)
            ctx.saveGState()
            ctx.addPath(CGPath(roundedRect: inner, cornerWidth: r - 4, cornerHeight: r - 4, transform: nil))
            ctx.clip()
            linear(ctx, [rgb(1, 0.86, 0.38), rgb(0.96, 0.58, 0.14)], [0, 1],
                   from: CGPoint(x: 0, y: inner.minY), to: CGPoint(x: 0, y: inner.maxY))
            ctx.setFillColor(UIColor(white: 1, alpha: 0.3).cgColor)
            ctx.fill(CGRect(x: inner.minX, y: inner.minY, width: inner.width, height: inner.height * 0.42))
            ctx.restoreGState()
        }
    }

    static func badge(size: CGSize, color: UIColor) -> SKTexture {
        render(size) { ctx in
            ctx.addPath(CGPath(roundedRect: CGRect(origin: .zero, size: size),
                               cornerWidth: size.height / 2, cornerHeight: size.height / 2, transform: nil))
            ctx.setFillColor(color.cgColor)
            ctx.fillPath()
        }
    }

    static func ring(diameter: CGFloat) -> SKTexture {
        render(CGSize(width: diameter, height: diameter)) { ctx in
            ctx.setStrokeColor(UIColor(white: 1, alpha: 0.95).cgColor)
            ctx.setLineWidth(4)
            ctx.strokeEllipse(in: CGRect(x: 3, y: 3, width: diameter - 6, height: diameter - 6))
        }
    }
}
