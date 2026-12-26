import Foundation
import CoreGraphics

/// Seconds in, physical cues out. Shared by the app, tests and the offline preview renderer.
struct AoiMotion {
    enum Mode { case resting, working, finishing, preview }
    static let loop = 12.0

    let time: Double
    let nod: Double
    let gaze: Double
    let openness: Double
    let breath: Double
    let sway: Double
    let stroke: Double
    let inkOpacity: Double
    let lift: Double
    let tip: CGPoint

    static func ease(_ x: Double) -> Double {
        let u = max(0, min(1, x))
        return u * u * (3 - 2 * u)
    }

    init(time: Double, mode: Mode, elapsed: Double) {
        self.time = time
        // Eye movements lead the neck. The loose hair has a slower response.
        let phase = elapsed.truncatingRemainder(dividingBy: Self.loop)
        func head(_ lag: Double, eye: Bool = false) -> Double {
            let x = (mode == .preview ? phase : elapsed) - lag
            let duration = eye ? 0.32 : 1.03
            let lead = eye ? 0.19 : 0.0
            switch mode {
            case .resting: return 0
            case .preview:
                return Self.ease((x - 1.35 + lead) / duration) - Self.ease((x - 8.96 + lead) / duration)
            case .working:
                let moment = x.truncatingRemainder(dividingBy: 76.8)
                return Self.ease((x + lead) / duration)
                    - Self.ease((moment - 65.35 + lead) / duration)
                    + Self.ease((moment - 70.35 + lead) / duration)
            case .finishing: return 1 - Self.ease((x - 0.18 + lead) / duration)
            }
        }
        let n = head(0)
        nod = n
        gaze = head(0, eye: true)
        breath = sin(time * .pi / 2 - 0.7) * 0.8 + sin(time * .pi) * 0.12
        sway = (n - head(0.20)) * 43 + sin(time * .pi / 2) * 3 + sin(time * .pi * 2 / 3) * 1.8

        let blinkClock = time.truncatingRemainder(dividingBy: Self.loop)
        func blink(_ start: Double) -> Double {
            Self.ease((blinkClock - start) / 0.087) - Self.ease((blinkClock - start - 0.106) / 0.135)
        }
        openness = 1 - blink(0.61) - blink(4.21) - blink(7.49) - blink(10.86)

        let local: Double
        let cycle = elapsed.truncatingRemainder(dividingBy: 76.8)
        switch mode {
        case .preview: local = min(6.4, phase - 2.52)
        case .working:
            // Replace every eleventh line with a rest. Keep the pencil up through the glance.
            local = cycle >= 65.17 && cycle < 71.57 ? cycle - 71.57 : elapsed - 1.17
        default: local = -1
        }
        let clock = mode == .preview ? max(0, local) : max(0, local).truncatingRemainder(dividingBy: 6.4)
        let contact = Self.ease((local + 0.22) / 0.22) * Self.ease((n - 0.8) * 5)
        let fraction = min(1, clock / 5.82)
        let distance = fraction + 0.019 * sin(6 * .pi * fraction) + 0.013 * sin(10 * .pi * fraction)
        let returnPhase = Self.ease((clock - 5.82) / 0.58)
        let returningToRest = mode == .preview || (mode == .working && cycle > 64.58 && cycle < 65.17)
        let pause = Self.ease((clock - 5.82) / 0.15)
            - (returningToRest ? 0 : Self.ease((clock - 6.22) / 0.18))
        let up = 1 - contact * (1 - pause)
        lift = up
        stroke = local < 0 ? 0 : distance
        inkOpacity = contact * (1 - returnPhase)
        // Travel directly back above the paper instead of retracing the loops in reverse.
        let end = Self.ink(distance)
        let origin = Self.ink(0)
        let point = CGPoint(x: end.x + (origin.x - end.x) * returnPhase,
                            y: end.y + (origin.y - end.y) * returnPhase)
        tip = CGPoint(x: point.x - 5 * up, y: point.y - 16 * up)
    }

    static func ink(_ u: Double) -> CGPoint {
        let a = u * .pi * 2
        return CGPoint(x: 166 + 53 * u + 4.2 * sin(13 * a),
                       y: 965 - 7 * sin(a / 2) + 5 * cos(13 * a) + 2.8 * sin(3 * a))
    }
}
