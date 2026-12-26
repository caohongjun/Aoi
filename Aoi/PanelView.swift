import SwiftUI
import UserNotifications

struct PanelView: View {
    let panel: Panel
    let store: FocusStore
    let season: Season
    @Environment(\.dismiss) private var dismiss
    @State private var reply: String?
    @AppStorage("lastChoice") private var lastChoice = ""

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Label(panel.rawValue, systemImage: panel.icon)
                    .font(.title2.weight(.medium))
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark.circle.fill").font(.title2).frame(width: 44, height: 44)
                }.accessibilityLabel("關閉")
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch panel {
                    case .chat: chat
                    case .story: story
                    case .journal: journal
                    case .wardrobe: wardrobe
                    case .settings: SettingsView()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom)
            }
        }
        .padding(.horizontal, 24).padding(.top, 20)
        .foregroundStyle(Color.paper)
        .tint(.honey)
        .presentationDetents([.fraction(0.51), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.ink)
    }

    @ViewBuilder private var chat: some View {
        let greetings = season.greetings
        let greeting = greetings.isEmpty ? "嗨，今天過得好嗎？" : greetings[store.fragments % greetings.count]
        Text("葵  ·  Aoi").foregroundStyle(Color.honey)
        Text(reply ?? greeting)
            .font(.title3).lineSpacing(5)
        if reply == nil {
            ForEach(season.choices.sorted { $0.id == lastChoice && $1.id != lastChoice }) { choice in
                Button {
                    lastChoice = choice.id
                    reply = choice.reply
                } label: {
                    HStack {
                        Text(choice.title)
                        Spacer()
                        Image(systemName: "chevron.right")
                    }.rowStyle()
                }.buttonStyle(.plain)
            }
        } else {
            Button("再聊聊") { reply = nil }.buttonStyle(.bordered)
            Button("回到畫室") { dismiss() }.buttonStyle(.bordered)
        }
    }

    @ViewBuilder private var story: some View {
        Text("第一季  ·  \(season.title)").font(.title3)
        Label("\(store.fragments) 枚記憶碎片", systemImage: "sparkles").foregroundStyle(Color.honey)
        ForEach(season.chapters) { chapter in
            let unlocked = store.fragments >= chapter.required
            HStack {
                Image(systemName: unlocked ? "book" : "lock")
                Text(chapter.title)
                Spacer()
                Text(unlocked ? "故事籌備中" : "\(store.fragments) / \(chapter.required)")
                    .font(.footnote)
            }
            .rowStyle()
            .opacity(unlocked ? 1 : 0.68)
        }
    }

    @ViewBuilder private var journal: some View {
        let today = store.history.filter { Calendar.current.isDateInToday($0.endsAt) }
        let seconds = today.reduce(0) { $0 + Int($1.endsAt.timeIntervalSince($1.startedAt)) }
        Text("今日專注  ·  \(seconds / 60) 分 \(seconds % 60) 秒")
            .font(.title3).foregroundStyle(Color.honey)
        if store.history.isEmpty {
            Text("完成第一次專注後，這裡會記下你和葵一起度過的時間。")
        } else {
            LazyVStack(spacing: 10) {
                ForEach(store.history) { record in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(record.goal.isEmpty ? "一起專注" : record.goal)
                            Spacer()
                            Label("+1", systemImage: "sparkles").foregroundStyle(Color.honey)
                        }
                        Text(record.endsAt, format: .dateTime.year().month().day().hour().minute())
                            .font(.footnote).foregroundStyle(.secondary)
                    }.rowStyle()
                }
            }
        }
    }

    private var wardrobe: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("米白針織衫  ·  穿著中", systemImage: "checkmark.circle.fill")
                .foregroundStyle(Color.honey)
            Label("向日葵髮夾  ·  配戴中", systemImage: "sun.max")
            Text("新的穿搭正在準備中。").foregroundStyle(.secondary)
        }.rowStyle()
    }
}

private extension View {
    func rowStyle() -> some View {
        padding(15).frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 15))
    }
}

private struct SettingsView: View {
    @AppStorage("effects") private var effects = true
    @AppStorage("keepAwake") private var keepAwake = false
    @AppStorage("reminders") private var reminders = false
    @AppStorage("demo") private var demo = false
    @State private var blocked = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 22) {
            Toggle("畫室光影", isOn: $effects)
            Toggle("專注時保持螢幕亮起", isOn: $keepAwake)
            Toggle("專注結束通知", isOn: Binding(get: { reminders }, set: { enabled in
                if !enabled { reminders = false; return }
                Task {
                    let allowed = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
                    reminders = allowed == true
                    blocked = !reminders
                }
            }))
            if blocked, let url = URL(string: UIApplication.openSettingsURLString) {
                Button("在系統設定中允許通知") { openURL(url) }
            }
            #if DEBUG
            Divider()
            Toggle("30 秒體驗模式", isOn: $demo)
            Text("僅供開發測試。體驗完成也會寫入日記並獲得碎片。")
                .font(.footnote).foregroundStyle(.secondary)
            #endif
        }
        .tint(.orange)
    }
}

struct RewardView: View {
    let fragments: Int
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "sparkles").font(.largeTitle).foregroundStyle(Color.honey)
            Text("專注完成").font(.title2.bold())
            Text("記憶碎片 +1  ·  已收集 \(fragments) 枚")
            Button("收下碎片") { dismiss() }
                .padding(.horizontal, 40).padding(.vertical, 13)
                .background(Color.honey, in: Capsule()).foregroundStyle(Color.ink)
        }
        .foregroundStyle(Color.paper)
        .presentationDetents([.height(270)])
        .presentationBackground(Color.ink)
    }
}
