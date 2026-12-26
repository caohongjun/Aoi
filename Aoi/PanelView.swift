import SwiftUI
import UserNotifications

struct PanelView: View {
    let panel: Panel
    let store: FocusStore
    let season: Season
    @Binding var goal: String
    @Environment(\.dismiss) private var dismiss
    @State private var reply: Season.Choice?
    @State private var chapter: Season.Chapter?
    @AppStorage("outfit") private var outfit = Outfit.ivory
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
        .sheet(item: $chapter) { item in ChapterReader(chapter: item) }
    }

    @ViewBuilder private var chat: some View {
        let greetings = season.greetings
        let greeting = greetings.isEmpty ? "嗨，今天過得好嗎？" : greetings[store.fragments % greetings.count]
        Text("葵  ·  Aoi").foregroundStyle(Color.honey)
        let previous = season.choices.first { $0.id == lastChoice }
        Text(reply?.reply ?? previous?.followUp ?? greeting)
            .font(.title3).lineSpacing(5)
        if reply == nil {
            ForEach(season.choices.sorted { $0.id == lastChoice && $1.id != lastChoice }) { choice in
                Button {
                    lastChoice = choice.id
                    reply = choice
                } label: {
                    HStack {
                        Text(choice.title)
                        Spacer()
                        Image(systemName: "chevron.right")
                    }.rowStyle()
                }.buttonStyle(.plain)
            }
        } else if let reply {
            if !reply.goal.isEmpty {
                Button("設為這次目標") {
                    goal = reply.goal
                    dismiss()
                }.buttonStyle(.borderedProminent).foregroundStyle(Color.ink)
            }
            Button("再聊聊") { self.reply = nil }.buttonStyle(.bordered)
            Button("回到畫室") { dismiss() }.buttonStyle(.bordered)
        }
    }

    @ViewBuilder private var story: some View {
        HStack {
            Text("第一季  ·  \(season.title)").font(.title3)
            Spacer()
            Label("\(store.fragments)", systemImage: "sparkles").foregroundStyle(Color.honey)
                .accessibilityLabel("記憶碎片 \(store.fragments) 枚")
        }
        ChapterProgress(season: season, fragments: store.fragments)
        ForEach(season.chapters) { chapter in
            ChapterRow(chapter: chapter, fragments: store.fragments) { self.chapter = chapter }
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
        HStack(spacing: 14) {
            ForEach(Outfit.allCases, id: \.self) { item in
                Button { outfit = item } label: {
                    VStack(alignment: .leading, spacing: 7) {
                        Image(item.asset(.idle)).resizable().scaledToFill()
                            .frame(height: 138, alignment: .center).clipped()
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        Label(item.name, systemImage: outfit == item ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(outfit == item ? Color.honey : .paper)
                        Text(item.accessory).font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.name)
                .accessibilityIdentifier("outfit." + item.rawValue)
                .accessibilityAddTraits(outfit == item ? .isSelected : [])
            }
        }
    }
}

private struct ChapterRow: View {
    let chapter: Season.Chapter
    let fragments: Int
    let open: () -> Void
    @AppStorage private var read: Bool
    @AppStorage private var bookmark: Int

    init(chapter: Season.Chapter, fragments: Int, open: @escaping () -> Void) {
        self.chapter = chapter
        self.fragments = fragments
        self.open = open
        _read = AppStorage(wrappedValue: false, "read." + chapter.id)
        _bookmark = AppStorage(wrappedValue: 0, "bookmark." + chapter.id)
    }

    var body: some View {
        let unlocked = chapter.unlocked(with: fragments)
        Button(action: open) {
            HStack {
                Image(systemName: unlocked ? "book" : "lock")
                Text(chapter.title)
                Spacer()
                Text(unlocked ? (bookmark > 0 ? "繼續閱讀" : (read ? "重讀" : "閱讀"))
                     : "\(fragments) / \(chapter.required)").font(.footnote)
            }.rowStyle()
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
        .opacity(unlocked ? 1 : 0.65)
        .accessibilityIdentifier(chapter.id)
    }
}

private struct ChapterReader: View {
    let chapter: Season.Chapter
    @AppStorage private var read: Bool
    @AppStorage private var bookmark: Int
    @Environment(\.dismiss) private var dismiss

    init(chapter: Season.Chapter) {
        self.chapter = chapter
        _read = AppStorage(wrappedValue: false, "read." + chapter.id)
        _bookmark = AppStorage(wrappedValue: 0, "bookmark." + chapter.id)
    }

    var body: some View {
        let index = max(0, min(bookmark, chapter.pages.count - 1))
        let last = index + 1 >= chapter.pages.count
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                Text(chapter.title).font(.title2.bold())
                Spacer()
                Button("稍後再讀") { dismiss() }
            }
            Text("試讀  ·  \(index + 1) / \(chapter.pages.count)").foregroundStyle(Color.honey)
            ScrollView {
                Text(chapter.pages[index]).font(.title3).lineSpacing(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }.id(index)
            HStack {
                Button("上一頁") { bookmark = index - 1 }.disabled(index == 0)
                Spacer()
                Button(last ? "讀完了" : "下一頁") {
                    if last {
                        read = true
                        bookmark = 0
                        dismiss()
                    } else { bookmark = index + 1 }
                }.buttonStyle(.borderedProminent).foregroundStyle(Color.ink)
            }
        }
        .padding(28).tint(.honey).foregroundStyle(Color.paper)
        .presentationBackground(Color.ink).presentationDetents([.medium, .large])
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
    @AppStorage("surf") private var surf = false
    @AppStorage("nativeMotion") private var nativeMotion = false
    @AppStorage("volume") private var volume = 0.45
    @State private var blocked = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 22) {
            Toggle("海浪聲", isOn: $surf)
            if surf {
                Slider(value: $volume, in: 0...1) {
                    Text("海浪音量")
                } minimumValueLabel: { Image(systemName: "speaker") }
                maximumValueLabel: { Image(systemName: "speaker.wave.3") }
            }
            Toggle("原生角色動畫", isOn: $nativeMotion)
            Toggle("畫室動態效果", isOn: $effects)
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

private struct ChapterProgress: View {
    let season: Season
    let fragments: Int

    var body: some View {
        if let next = season.nextChapter(after: fragments) {
            VStack(spacing: 8) {
                HStack {
                    Text("再收集 \(next.required - fragments) 枚就能解鎖下一章")
                    Spacer()
                    Text("\(fragments) / \(next.required)").monospacedDigit()
                }
                .font(.subheadline)
                ProgressView(value: Double(fragments), total: Double(next.required))
                    .tint(.honey).accessibilityLabel("下一章進度")
            }
        } else {
            Label("第一季全篇已解鎖", systemImage: "book.closed.fill")
                .foregroundStyle(Color.honey)
        }
    }
}

struct RewardView: View {
    let season: Season
    let fragments: Int
    @Environment(\.dismiss) private var dismiss
    @State private var reading: Season.Chapter?

    var body: some View {
        if let reading {
            ChapterReader(chapter: reading)
        } else {
            let unlocked = season.newlyUnlocked(at: fragments)
            ScrollView {
                VStack(spacing: 18) {
                    Label("專注完成", systemImage: "sparkles")
                        .font(.title2.bold()).foregroundStyle(Color.honey)
                    Text(unlocked == nil ? "「你做到了！跟你一起，我也多畫了幾筆。」" : "「謝謝你陪我。我好像又想起了一點……」")
                        .multilineTextAlignment(.center).lineSpacing(4)
                    VStack(spacing: 14) {
                        Text("記憶碎片 +1  ·  已收集 \(fragments) 枚").font(.headline)
                        if let unlocked {
                            Text("已解鎖「\(unlocked.title)」").foregroundStyle(Color.honey)
                        } else {
                            ChapterProgress(season: season, fragments: fragments)
                        }
                    }.rowStyle()
                    if let unlocked {
                        Button { reading = unlocked } label: {
                            Label("和葵一起讀", systemImage: "book")
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(Color.honey, in: Capsule()).foregroundStyle(Color.ink)
                        }
                        .accessibilityIdentifier("readUnlocked")
                    }
                    Button { dismiss() } label: {
                        Text(unlocked == nil ? "收下碎片" : "稍後再讀")
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .background(unlocked == nil ? Color.honey : .clear, in: Capsule())
                            .foregroundStyle(unlocked == nil ? Color.ink : .paper)
                    }
                }
                .padding(24)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.paper)
            .presentationDetents([.height(unlocked == nil ? 330 : 378), .large])
            .presentationBackground(Color.ink)
        }
    }
}
