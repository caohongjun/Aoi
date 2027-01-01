import SpriteKit
import SwiftUI

enum AoiPose: String {
    case idle = "AoiIdle"
    case drawing = "AoiDrawing"
}

enum Outfit: String, CaseIterable {
    case ivory, teal

    var name: String { self == .ivory ? "米白針織衫" : "海藍上衣" }
    var accessory: String { self == .ivory ? "向日葵髮夾" : "白雛菊髮夾" }

    func asset(_ pose: AoiPose) -> String {
        self == .ivory ? pose.rawValue : (pose == .idle ? "TealIdle" : "TealDrawing")
    }
}

struct StudioView: View {
    let pose: AoiPose
    let animate: Bool
    @State private var dust = SunlightScene()
    @AppStorage("outfit") private var outfit = Outfit.ivory
    @AppStorage("live2D") private var live2D = true
    @AppStorage("effects") private var effects = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if live2D && effects && !reduceMotion {
                    Live2DStudio(pose: pose, animate: animate)
                } else {
                    Image(outfit.asset(pose))
                        .resizable().scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                }
                if animate {
                    SpriteView(scene: dust, preferredFramesPerSecond: 24, options: [.allowsTransparency])
                }
                LinearGradient(stops: [
                    .init(color: .black.opacity(0.36), location: 0),
                    .init(color: .clear, location: 0.18),
                    .init(color: .clear, location: 0.53),
                    .init(color: Color.ink.opacity(0.28), location: 0.69),
                    .init(color: Color.ink.opacity(0.72), location: 1)
                ], startPoint: .top, endPoint: .bottom)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

private final class SunlightScene: SKScene {
    override func didMove(to view: SKView) {
        guard children.isEmpty else { return }
        size = CGSize(width: 400, height: 840)
        scaleMode = .aspectFill
        backgroundColor = .clear
        for _ in 0..<22 {
            let mote = SKShapeNode(circleOfRadius: .random(in: 0.5...1.35))
            mote.fillColor = .init(red: 1, green: 0.88, blue: 0.55, alpha: 1)
            mote.strokeColor = .clear
            mote.glowWidth = 1
            mote.alpha = 0
            let x = CGFloat.random(in: 5...175)
            let y = CGFloat.random(in: 290...695)
            let duration = Double.random(in: 6...11)
            let drift = SKAction.group([
                .moveBy(x: 18, y: 48, duration: duration),
                .sequence([.fadeAlpha(to: 0.68, duration: duration * 0.4),
                           .fadeOut(withDuration: duration * 0.6)])
            ])
            mote.run(.repeatForever(.sequence([
                .move(to: CGPoint(x: x, y: y), duration: 0),
                .wait(forDuration: .random(in: 0...4)), drift
            ])))
            addChild(mote)
        }
    }
}
