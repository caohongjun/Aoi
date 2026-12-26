import SpriteKit
import SwiftUI

enum AoiPose: String {
    case idle = "AoiIdle"
    case drawing = "AoiDrawing"
}

struct StudioView: View {
    let pose: AoiPose
    let animate: Bool
    @State private var dust = SunlightScene()

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Image(pose.rawValue)
                    .resizable().scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .center)
                    .clipped()
                    .id(pose)
                    .transition(.opacity)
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
            .animation(animate ? .easeInOut(duration: 0.42) : nil, value: pose)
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
