import Foundation
import CoreGraphics

/// All positions are in the 872 × 1804 artwork, with the origin at top left.
struct AoiMotion {
    enum Mode { case resting, working, finishing, preview }

    static let loop = 12.0
    static let pencil = CGPoint(x: 170, y: 972)
    let focus, gaze, eyeOpen, hair: Double
    let breath: Double
    let stroke: Double
    let inkOpacity: Double
    let lift: Double
    let tip: CGPoint

    static func ease(_ x: Double) -> Double {
        let u = max(0, min(1, x))
        return u * u * (3 - 2 * u)
    }

    init(time: Double, mode: Mode, elapsed: Double) {
        let phase = elapsed.truncatingRemainder(dividingBy: Self.loop)
        let cycle = elapsed.truncatingRemainder(dividingBy: 76.8)
        let blinkClock = time.truncatingRemainder(dividingBy: Self.loop)
        // Eyes lead the head during a nod. The follow-through of the hair
        // lags the head, while the wrist stays planted until the nod ends.
        let lowering: Double
        let local: Double
        let lastLine: Bool
        switch mode {
        case .preview:
            lowering = min(phase - 1.35, 9.98 - phase)
            local = min(6.4, phase - 2.52)
            lastLine = true
        case .working:
            // Pause every eleventh line to look up, including at cycle boundaries.
            lowering = min(elapsed, max(66.32 - cycle, cycle - 70.39))
            local = cycle >= 65.17 && cycle < 71.57 ? cycle - 71.57 : elapsed - 1.17
            lastLine = cycle >= 58.77 && cycle < 65.17
        case .finishing:
            lowering = 1.02 - elapsed
            local = -1
            lastLine = true
        case .resting:
            lowering = -1
            local = -1
            lastLine = true
        }
        breath = sin(time * .pi / 2 - 0.7) * 0.8 + sin(time * .pi) * 0.12

        let nod = Self.ease((lowering - 0.09) / 0.84)
        focus = nod - 0.045 * (1 - nod) * (1 + sin(time * .pi / 3))
        gaze = -Self.ease(lowering / 0.31)
        hair = 0.41 * sin(time * .pi / 2 - 1.2) + 0.47 * sin(nod * .pi)
        func blink(_ t: Double) -> Double {
            Self.ease(t / 0.086) - Self.ease((t - 0.114) / 0.139)
        }
        let idleBlink = max(blink(blinkClock - 0.62), blink(blinkClock - 4.25),
                            blink(blinkClock - 7.64), blink(blinkClock - 10.86))
        eyeOpen = 1 - max(idleBlink, blink(lowering - 0.04))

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
