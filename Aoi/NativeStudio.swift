import SwiftUI

private extension AoiArtwork {
    static let ivorySet = AoiArtwork(teal: false) { UIImage(named: $0)?.cgImage }
    static let tealSet = AoiArtwork(teal: true) { UIImage(named: $0)?.cgImage }
}

/// The clock stops redrawing when a sheet covers the studio or the app goes inactive.
struct NativeStudio: View {
    let pose: AoiPose
    let animate: Bool
    var preview = false
    @AppStorage("outfit") private var outfit = Outfit.ivory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @State private var start = ProcessInfo.processInfo.systemUptime
    @State private var changed: TimeInterval?
    @State private var paused: TimeInterval?

    private var running: Bool { animate && phase == .active && !reduceMotion }

    var body: some View {
        GeometryReader { proxy in
            if let art = outfit == .teal ? AoiArtwork.tealSet : AoiArtwork.ivorySet {
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !running)) { _ in
                    let motion = sample(at: paused ?? ProcessInfo.processInfo.systemUptime)
                    Canvas(opaque: true, rendersAsynchronously: true) { context, size in
                        context.withCGContext { c in
                            let scale = max(size.width/872, size.height/1804)
                            c.translateBy(x:(size.width-872*scale)/2, y:(size.height-1804*scale)/2)
                            c.scaleBy(x:scale,y:scale)
                            AoiPainter(c: c, m: motion, art: art).draw()
                        }
                    }
                }
            } else {
                Image(outfit.asset(pose))
                    .resizable().scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
            }
        }
        .ignoresSafeArea()
        .onChange(of: pose) { _, _ in changed = paused ?? ProcessInfo.processInfo.systemUptime }
        .onChange(of: running, initial: true) { _, isRunning in
            let now = ProcessInfo.processInfo.systemUptime
            if isRunning, let paused {
                start += now - paused
                if let changed { self.changed = changed + now - paused }
                self.paused = nil
            } else if !isRunning { paused = now }
        }
    }

    private func sample(at time: TimeInterval) -> AoiMotion {
        let elapsed = max(0, time - (changed ?? start))
        let mode: AoiMotion.Mode
        if preview { mode = .preview }
        else if pose == .drawing { mode = .working }
        else if changed != nil && elapsed < 1.3 { mode = .finishing }
        else { mode = .resting }
        return AoiMotion(time: time - start, mode: mode, elapsed: elapsed)
    }
}

struct MotionPreview: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("nativeMotion") private var enabled = false
    @AppStorage("outfit") private var outfit = Outfit.ivory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            NativeStudio(pose: .idle, animate: true, preview: true)
            LinearGradient(colors: [.black.opacity(0.52), .clear, .clear, .black.opacity(0.68)],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 18) {
                HStack {
                    Label("動作預覽", systemImage: "play.circle")
                        .font(.headline)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill").font(.title).frame(width: 44, height: 44)
                    }.accessibilityLabel("關閉預覽")
                }
                Spacer()
                if reduceMotion {
                    Text("系統已開啟「減少動態效果」，目前顯示靜止畫面。")
                } else {
                    Text("12 秒循環  ·  不計入專注紀錄")
                }
                Picker("穿搭", selection: $outfit) {
                    ForEach(Outfit.allCases, id: \.self) { item in Text(item.name).tag(item) }
                }.pickerStyle(.segmented)
                Button {
                    enabled.toggle()
                    dismiss()
                } label: {
                    Text(enabled ? "切回原版立繪" : "在畫室使用動畫")
                        .font(.headline).foregroundStyle(Color.ink)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(Color.honey, in: Capsule())
                }.accessibilityIdentifier("switchMotion")
            }
            .padding(.horizontal, 26).padding(.bottom, 22)
            .foregroundStyle(Color.paper)
        }
        .statusBarHidden()
    }
}
