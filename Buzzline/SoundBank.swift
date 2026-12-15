import AVFoundation

/// All sound effects are synthesized at launch, so the game ships with no audio assets.
final class SoundBank {
    static let shared = SoundBank()

    enum Effect: CaseIterable { case flap, point, hit, fall, swoosh }

    private var players: [Effect: [AVAudioPlayer]] = [:]
    private var cursor: [Effect: Int] = [:]
    private static let rate = 44_100.0

    private init() {
        // .ambient respects the silent switch and mixes with the user's music.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)

        for effect in Effect.allCases {
            let data = SoundBank.wav(SoundBank.samples(for: effect))
            players[effect] = (0..<3).compactMap { _ in
                guard let p = try? AVAudioPlayer(data: data) else { return nil }
                p.volume = SoundBank.volume(for: effect)
                p.prepareToPlay()
                return p
            }
        }
    }

    func play(_ effect: Effect) {
        guard let list = players[effect], !list.isEmpty else { return }
        let i = cursor[effect, default: 0]
        let p = list[i]
        p.currentTime = 0
        p.play()
        cursor[effect] = (i + 1) % list.count
    }

    // MARK: - Synthesis

    private static func volume(for e: Effect) -> Float {
        switch e {
        case .flap: return 0.45
        case .point: return 0.55
        case .hit: return 0.9
        case .fall: return 0.5
        case .swoosh: return 0.45
        }
    }

    private static func samples(for e: Effect) -> [Float] {
        switch e {
        case .flap:
            // Quick airy "fwip"
            return tone(0.10, from: 340, to: 820, noise: 0.55, decay: 7)
        case .point:
            // Bright two-note chime
            return tone(0.07, from: 1175, to: 1175, decay: 1.5)
                 + tone(0.26, from: 1568, to: 1568, decay: 5)
        case .hit:
            // Punchy thud
            return tone(0.16, from: 180, to: 60, noise: 0.6, square: true, decay: 9)
        case .fall:
            // Descending whistle
            return tone(0.45, from: 720, to: 160, decay: 3)
        case .swoosh:
            return tone(0.32, from: 200, to: 500, noise: 0.95, decay: 0, envelope: { p in sin(p * .pi) })
        }
    }

    private static func tone(_ duration: Double,
                             from f0: Double, to f1: Double,
                             noise: Double = 0, square: Bool = false,
                             decay: Double = 6,
                             envelope: ((Double) -> Double)? = nil) -> [Float] {
        let n = Int(duration * rate)
        var out = [Float](repeating: 0, count: n)
        var phase = 0.0
        var lowpass = 0.0
        for i in 0..<n {
            let t = Double(i) / rate
            let p = t / duration
            let f = f0 + (f1 - f0) * p
            phase += 2 * .pi * f / rate
            var s = square ? (sin(phase) >= 0 ? 0.55 : -0.55) : sin(phase)
            if noise > 0 {
                lowpass += (Double.random(in: -1...1) - lowpass) * 0.22
                s = s * (1 - noise) + lowpass * noise * 2.2
            }
            let env = envelope?(p) ?? (min(1, t / 0.004) * exp(-decay * p) * min(1, (1 - p) * 20))
            out[i] = Float(s * env)
        }
        return out
    }

    private static func wav(_ samples: [Float]) -> Data {
        var d = Data()
        func str(_ s: String) { d.append(contentsOf: Array(s.utf8)) }
        func u32(_ v: UInt32) { var x = v.littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { var x = v.littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }

        let byteCount = UInt32(samples.count * 2)
        str("RIFF"); u32(36 + byteCount); str("WAVE")
        str("fmt "); u32(16); u16(1); u16(1)
        u32(UInt32(rate)); u32(UInt32(rate) * 2); u16(2); u16(16)
        str("data"); u32(byteCount)
        for v in samples {
            let clamped = max(-1, min(1, v))
            u16(UInt16(bitPattern: Int16(clamped * 32_000)))
        }
        return d
    }
}
