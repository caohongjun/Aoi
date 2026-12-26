import SwiftUI
import UserNotifications

extension Color {
    static let honey = Color(red: 1, green: 0.87, blue: 0.56)
    static let ink = Color(red: 0.14, green: 0.085, blue: 0.12)
    static let paper = Color(red: 1, green: 0.96, blue: 0.87)
}

enum Panel: String, Identifiable {
    case chat = "聊天", story = "故事", journal = "日記", wardrobe = "衣櫃", settings = "設定"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .chat: "ellipsis.bubble"
        case .story: "book"
        case .journal: "book.closed"
        case .wardrobe: "hanger"
        case .settings: "gearshape"
        }
    }
}

struct HomeView: View {
    @Bindable var store: FocusStore
    let season: Season
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("effects") private var effects = true
    @AppStorage("reminders") private var reminders = false
    @AppStorage("keepAwake") private var keepAwake = false
    @AppStorage("demo") private var demo = false
    @State private var panel: Panel?
    @State private var showPreview = ProcessInfo.processInfo.arguments.contains("-preview-motion")
    @State private var confirmStop = false
    @State private var goal = ""
    @State private var now = Date.now
    @FocusState private var editingGoal: Bool

    private var duration: Int {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-short-session") { return 5 }
        if demo { return 30 }
        #endif
        return 1500
    }

    var body: some View {
        ZStack {
            StudioView(pose: store.active == nil ? .idle : .drawing,
                       animate: effects && !reduceMotion && phase == .active && panel == nil && !showPreview)
            VStack(spacing: 0) {
                header
                Spacer(minLength: 0)
                if store.active == nil && !editingGoal {
                    Button { panel = .chat } label: {
                        Color.clear.contentShape(Rectangle())
                    }
                    .accessibilityLabel("跟葵聊天")
                }
                Spacer(minLength: 0)
                controls
                if store.active == nil && !editingGoal { menu }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 14)
        }
        .foregroundStyle(Color.paper)
        .buttonStyle(.plain)
        .background(Color.ink.ignoresSafeArea())
        .statusBarHidden()
        .fullScreenCover(isPresented: $showPreview) {
            MotionPreview()
        }
        .sheet(item: $panel) { selected in
            PanelView(panel: selected, store: store, season: season, goal: $goal)
        }
        .sheet(isPresented: $store.showReward) {
            RewardView(season: season, fragments: store.fragments)
        }
        .confirmationDialog("要先休息一下嗎？", isPresented: $confirmStop, titleVisibility: .visible) {
            Button("結束專注", role: .destructive) {
                guard let session = store.active else { return }
                let draft = session.goal
                store.abandon()
                if store.active == nil && !store.showReward { goal = draft }
            }
            Button("繼續專注", role: .cancel) {}
        } message: {
            Text("葵「沒關係，我會幫你留著位子。」\n這次不會獲得碎片，也不會寫入日記。")
        }
        .alert("提醒", isPresented: Binding(get: { store.errorMessage != nil },
                                         set: { if !$0 { store.errorMessage = nil } })) {
            Button("好") { store.errorMessage = nil }
        } message: { Text(store.errorMessage ?? "") }
        .onChange(of: phase, initial: true) { _, value in
            if value == .active { tick() }
        }
        .onChange(of: phase == .active && keepAwake && store.active != nil, initial: true) { _, keep in
            UIApplication.shared.isIdleTimerDisabled = keep
        }
        .onChange(of: store.active?.id) { old, _ in
            if let old {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [old.uuidString])
                confirmStop = false
            }
        }
        .task(id: store.active?.id) {
            guard let session = store.active, reminders else { return }
            do { try await Reminder.schedule(session) }
            catch { if !Task.isCancelled { store.errorMessage = "無法排定通知，專注計時仍會繼續。" } }
        }
        .task(id: phase == .active ? store.active?.id : nil) {
            while phase == .active && store.active != nil && !Task.isCancelled {
                tick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func tick() {
        now = .now
        if store.errorMessage == nil { store.refresh(now: now) }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text("Aoi With You")
                .font(.custom("SnellRoundhand-Bold", size: 30))
                .minimumScaleFactor(0.75)
            Image(systemName: "sun.max.fill").foregroundStyle(Color.honey)
            Spacer()
            if store.active == nil {
                Button { showPreview = true } label: {
                    Image(systemName: "play.circle").font(.title2).frame(width: 44, height: 44)
                }
                .accessibilityLabel("動作預覽")
                .accessibilityIdentifier("motionPreview")
                Button { panel = .story } label: {
                    Label("\(store.fragments)", systemImage: "sparkles")
                        .font(.callout.weight(.medium))
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(.black.opacity(0.25), in: Capsule())
                }
                .accessibilityLabel("記憶碎片 \(store.fragments)")
                Button { panel = .settings } label: {
                    Image(systemName: "gearshape").font(.title2).frame(width: 44, height: 44)
                }
                .accessibilityLabel("設定")
            }
        }
        .lineLimit(1)
        .frame(height: 48)
        .shadow(color: .black.opacity(0.55), radius: 5)
    }

    private var controls: some View {
        let remaining = store.active?.remaining(at: now) ?? duration
        return VStack(spacing: 10) {
            if let active = store.active {
                Text(active.goal.isEmpty ? "和葵一起專注中" : active.goal)
                    .font(.headline).lineLimit(1).shadow(radius: 4)
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "pencil")
                    TextField("這次想做什麼？（選填）", text: $goal,
                              prompt: Text("這次想做什麼？（選填）").foregroundColor(.paper.opacity(0.9)))
                        .focused($editingGoal)
                        .onSubmit { editingGoal = false }
                        .submitLabel(.done)
                        .onChange(of: goal) { _, new in goal = String(new.prefix(40)) }
                        .accessibilityIdentifier("goal")
                }
                .font(.subheadline)
                .padding(.horizontal, 16).frame(width: 235, height: 39)
                .background(.black.opacity(0.32), in: Capsule())
            }
            Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                .font(.system(size: 76, weight: .light, design: .serif))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                .shadow(color: .ink.opacity(0.6), radius: 7)
                .accessibilityIdentifier("clock")
            if store.active == nil {
                Button {
                    editingGoal = false
                    now = .now
                    store.start(goal: goal, duration: TimeInterval(duration), now: now)
                    if store.active != nil { goal = "" }
                } label: {
                    Label("開始專注", systemImage: "play.fill")
                        .font(.title3.weight(.semibold))
                        .frame(maxWidth: 248, minHeight: 50)
                        .background(LinearGradient(colors: [.paper, .honey], startPoint: .topLeading, endPoint: .bottomTrailing), in: Capsule())
                        .foregroundStyle(Color.ink)
                }
                .accessibilityIdentifier("start")
            } else {
                Button { confirmStop = true } label: {
                    Label("提前結束", systemImage: "stop.fill")
                        .padding(.horizontal, 21).frame(height: 46)
                        .background(.black.opacity(0.25), in: Capsule())
                }
                .accessibilityIdentifier("stop")
                .padding(.bottom, 42)
            }
        }
    }

    private var menu: some View {
        HStack(spacing: 0) {
            ForEach([Panel.chat, .story, .journal, .wardrobe]) { item in
                Button { panel = item } label: {
                    VStack(spacing: 7) {
                        Image(systemName: item.icon).font(.system(size: 24, weight: .light)).frame(height: 27)
                        Text(item.rawValue).font(.subheadline).tracking(2)
                    }
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(item.rawValue)
            }
        }
        .padding(.top, 24)
    }
}
