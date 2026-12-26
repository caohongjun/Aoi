import AVFoundation
import SwiftUI

@MainActor
final class Ambience {
    private var player: AVAudioPlayer?

    func update(enabled: Bool, volume: Double) throws {
        guard enabled else {
            player?.pause()
            return
        }
        if player == nil {
            guard let url = Bundle.main.url(forResource: "Surf", withExtension: "wav") else {
                throw CocoaError(.fileNoSuchFile)
            }
            try AVAudioSession.sharedInstance().setCategory(.ambient)
            let clip = try AVAudioPlayer(contentsOf: url)
            clip.numberOfLoops = -1
            player = clip
        }
        player?.volume = Float(volume)
        if player?.isPlaying == false && player?.play() != true {
            throw CocoaError(.fileReadUnknown)
        }
    }
}

struct AmbienceModifier: ViewModifier {
    @State private var ambience = Ambience()
    @Environment(\.scenePhase) private var phase
    @AppStorage("surf") private var enabled = false
    @AppStorage("volume") private var volume = 0.45
    @State private var unavailable = false

    func body(content: Content) -> some View {
        content
            .onChange(of: enabled && phase == .active, initial: true) { _, _ in update() }
            .onChange(of: volume) { _, _ in update() }
            .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { event in
                if let value = event.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                   value == AVAudioSession.InterruptionType.ended.rawValue {
                    update()
                }
            }
            .alert("海浪聲暫時無法播放", isPresented: $unavailable) { Button("好") {} }
    }

    private func update() {
        do { try ambience.update(enabled: enabled && phase == .active, volume: volume) }
        catch { enabled = false; unavailable = true }
    }
}
