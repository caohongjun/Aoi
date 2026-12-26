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
    @AppStorage("nativeMotion") private var nativeMotion = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var blinking = false
    @State private var lookingUp = false

    private var displayedPose: AoiPose { animate && lookingUp ? .idle : pose }
    private var usesPainter: Bool { nativeMotion && !reduceMotion }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if usesPainter {
                    NativeStudio(pose: pose, animate: animate)
                } else {
                    Image(outfit.asset(displayedPose))
                    .resizable().scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .center)
                    .clipped()
                    .id(outfit.asset(displayedPose))
                    .transition(.opacity)
                }
                if !usesPainter && animate && displayedPose == .idle {
                    // Use the same small eyelid region on both aligned outfit frames.
                    let scale = max(proxy.size.width / 872, proxy.size.height / 1804)
                    Image("AoiBlink")
                        .resizable().scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .mask {
                            Capsule()
                                .frame(width: 205 * scale, height: 64 * scale)
                                .rotationEffect(.degrees(-22))
                                .blur(radius: 5 * scale)
                                .offset(x: 24 * scale, y: -402 * scale)
                        }
                        .opacity(blinking ? 1 : 0)
                        .animation(.linear(duration: 0.055), value: blinking)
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
            .animation(animate && !usesPainter ? .easeInOut(duration: 0.35) : nil, value: displayedPose)
            .animation(.easeOut(duration: 0.25), value: outfit)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .task(id: animate && !usesPainter ? pose : nil) {
            lookingUp = false
            blinking = false
            guard animate && !usesPainter else { return }
            do {
                while !Task.isCancelled {
                    if pose == .drawing {
                        try await Task.sleep(for: .seconds(Double.random(in: 65...125)))
                        lookingUp = true
                        try await Task.sleep(for: .seconds(1.5))
                    } else {
                        try await Task.sleep(for: .seconds(Double.random(in: 3...6)))
                    }
                    blinking = true
                    try await Task.sleep(for: .milliseconds(155))
                    blinking = false
                    if lookingUp {
                        try await Task.sleep(for: .seconds(1))
                        lookingUp = false
                    }
                }
            } catch { /* The new scene task resets both flags. */ }
        }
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
