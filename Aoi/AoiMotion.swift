import Foundation
import CoreGraphics

/// All positions are in the 872 × 1804 artwork, with the origin at top left.
struct AoiMotion {
    enum Mode { case resting, working, finishing, preview }
    enum Pose { case idle, blink, turn, drawing }

    static let loop = 12.0
    static let pencil = CGPoint(x: 170, y: 972)
    let pose: Pose
    let breath: Double
    let stroke: Double
    let inkOpacity: Double
    let lift: Double
    let tip: CGPoint

    /// The wrist, fingers and pencil rotate together. The nib is the registration point.
    var handTransform: CGAffineTransform {
        CGAffineTransform(translationX: tip.x, y: tip.y)
            .rotated(by: (Self.pencil.x - tip.x) * 0.0058)
            .translatedBy(x: -Self.pencil.x, y: -Self.pencil.y)
    }

    static func ease(_ x: Double) -> Double {
        let u = max(0, min(1, x))
        return u * u * (3 - 2 * u)
    }

    init(time: Double, mode: Mode, elapsed: Double) {
        let phase = elapsed.truncatingRemainder(dividingBy: Self.loop)
        let cycle = elapsed.truncatingRemainder(dividingBy: 76.8)
        let blinkClock = time.truncatingRemainder(dividingBy: Self.loop)
        let resting: Pose = (0.62..<0.76).contains(blinkClock) || (4.25..<4.38).contains(blinkClock)
            || (7.64..<7.8).contains(blinkClock) || (10.9..<11.03).contains(blinkClock) ? .blink : .idle
        // Animate on twos through the blink. Never interpolate facial landmarks or
        // blend two faces. The return traverses the exact same cels in reverse.
        func lowering(_ t: Double) -> Pose {
            if t < 0 { return resting }
            if t < 0.10 { return .blink }
            if t < 0.18 { return .turn }
            return .drawing
        }

        let local: Double
        let lastLine: Bool
        switch mode {
        case .preview:
            pose = lowering(min(phase - 1.75, 9.60 - phase))
            local = min(6.4, phase - 2.52)
            lastLine = true
        case .working:
            // Pause every eleventh line to look up, including at cycle boundaries.
            pose = lowering(min(elapsed, max(65.55 - cycle, cycle - 70.95)))
            local = cycle >= 65.17 && cycle < 71.57 ? cycle - 71.57 : elapsed - 1.17
            lastLine = cycle >= 58.77 && cycle < 65.17
        case .finishing:
            pose = lowering(0.28 - elapsed)
            local = -1
            lastLine = true
        case .resting:
            pose = resting
            local = -1
            lastLine = true
        }
        breath = sin(time * .pi / 2 - 0.7) * 0.8 + sin(time * .pi) * 0.12

        let clock = mode == .preview ? max(0, local) : max(0, local).truncatingRemainder(dividingBy: 6.4)
        let contact = Self.ease((local + 0.25) / 0.25)
        let fraction = min(1, clock / 5.82)
        let distance = fraction + 0.019 * sin(6 * .pi * fraction) + 0.013 * sin(10 * .pi * fraction)
        let returning = Self.ease((clock - 5.82) / 0.58)
        let pause = Self.ease((clock - 5.82) / 0.15)
            - (lastLine ? 0 : Self.ease((clock - 6.22) / 0.18))
        lift = 1 - contact * (1 - pause)
        stroke = distance
        inkOpacity = contact * (1 - returning)
        let end = Self.ink(distance)
        let start = Self.ink(0)
        tip = CGPoint(x: end.x + (start.x - end.x) * returning,
                      y: end.y + (start.y - end.y) * returning - 6 * lift)
    }

    static func ink(_ u: Double) -> CGPoint {
        let a = u * .pi * 2
        return CGPoint(x: pencil.x - 6 + 13 * u + 4.4 * sin(9 * a),
                       y: pencil.y - 3 * sin(a / 2) + 2.6 * sin(9 * a) + 1.2 * sin(3 * a))
    }
}
