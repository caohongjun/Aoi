import SwiftUI
import MetalKit

struct Live2DStudio: View {
    let pose: AoiPose
    let animate: Bool
    var preview = false
    @AppStorage("outfit") private var outfit = Outfit.ivory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @State private var unavailable = false

    var body: some View {
        GeometryReader { proxy in
            if reduceMotion || unavailable {
                Image(outfit.asset(pose)).resizable().scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height).clipped()
            } else {
                RigView(pose: pose, preview: preview, outfit: outfit,
                        running: animate && phase == .active, unavailable: $unavailable)
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
            if unavailable && preview {
                Text("模型暫時無法載入，已切回立繪。")
                    .padding().background(.ultraThinMaterial, in: Capsule())
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .ignoresSafeArea()
    }
}

private struct RigView: UIViewRepresentable {
    let pose: AoiPose
    let preview: Bool
    let outfit: Outfit
    let running: Bool
    @Binding var unavailable: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.isPaused = true
        view.isUserInteractionEnabled = false
        view.preferredFramesPerSecond = 60
        view.colorPixelFormat = .bgra8Unorm
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {
        let clock = context.coordinator
        if clock.outfit != outfit {
            do {
                guard let device = view.device, let root = Bundle.main.resourceURL else {
                    throw AoiLive2D.Failure.metalUnavailable
                }
                let directory = root.appendingPathComponent("Live2D")
                clock.renderer = try AoiLive2D(device: device, directory: directory, teal: outfit == .teal) { file in
                    UIImage(contentsOfFile: directory.appendingPathComponent(file).path)?.cgImage
                        ?? UIImage(named: (file as NSString).deletingPathExtension)?.cgImage
                }
                clock.outfit = outfit
            } catch {
                print("Aoi Live2D: \(error)")
                view.isPaused = true
                DispatchQueue.main.async { unavailable = true }
                return
            }
        }
        clock.preview = preview
        if clock.pose != pose {
            clock.pose = pose
            clock.changed = clock.time
        }
        if running != !view.isPaused {
            clock.previous = nil
            view.isPaused = !running
        }
    }

    static func dismantleUIView(_ view: MTKView, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
        coordinator.renderer = nil
    }

    final class Coordinator: NSObject, MTKViewDelegate {
        var renderer: AoiLive2D?
        var outfit: Outfit?
        var pose: AoiPose = .idle
        var preview = false
        var time = 0.0
        var changed: Double?
        var previous: Double?

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard let renderer, let drawable = view.currentDrawable else { return }
            let now = CACurrentMediaTime()
            time += min(0.1, max(0, now - (previous ?? now)))
            previous = now
            let elapsed = time - (changed ?? 0)
            let mode: AoiMotion.Mode
            if preview { mode = .preview }
            else if pose == .drawing { mode = .working }
            else if changed != nil && elapsed < 1.3 { mode = .finishing }
            else { mode = .resting }
            let motion = AoiMotion(time: time, mode: mode, elapsed: elapsed)
            guard let buffer = renderer.render(motion, into: drawable.texture) else { return }
            buffer.present(drawable)
            buffer.commit()
        }
    }
}

struct MotionPreview: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("live2D") private var enabled = true
    @AppStorage("outfit") private var outfit = Outfit.ivory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Live2DStudio(pose: .idle, animate: true, preview: true)
            LinearGradient(colors: [.black.opacity(0.52), .clear, .clear, .black.opacity(0.68)],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 18) {
                HStack {
                    Label("Live2D 預覽", systemImage: "play.circle")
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
                    Text(enabled ? "切回原版立繪" : "在畫室使用 Live2D")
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
