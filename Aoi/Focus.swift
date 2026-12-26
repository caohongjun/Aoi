import Foundation
import Observation
import SwiftData
import UserNotifications

@Model
final class FocusSession {
    @Attribute(.unique) var id: UUID
    var startedAt: Date
    var endsAt: Date
    var goal: String
    var completed = false

    init(goal: String, start: Date, duration: TimeInterval) {
        id = UUID()
        self.goal = goal.trimmingCharacters(in: .whitespacesAndNewlines)
        startedAt = start
        endsAt = start.addingTimeInterval(duration)
    }

    func remaining(at now: Date) -> Int {
        max(0, Int(ceil(endsAt.timeIntervalSince(now))))
    }
}

struct Season: Decodable {
    struct Chapter: Decodable, Identifiable {
        let id: String
        let title: String
        let required: Int
        let pages: [String]

        func unlocked(with fragments: Int) -> Bool { fragments >= required }
    }
    struct Choice: Decodable, Identifiable {
        let id: String
        let title: String
        let reply: String
        let followUp: String
        let goal: String
    }
    let id: String
    let title: String
    let chapters: [Chapter]
    let greetings: [String]
    let choices: [Choice]

    func newlyUnlocked(at fragments: Int) -> Chapter? {
        guard fragments > 0 else { return nil }
        return chapters.first { $0.required == fragments }
    }

    func nextChapter(after fragments: Int) -> Chapter? {
        chapters.filter { $0.required > fragments }.min { $0.required < $1.required }
    }

    static func load() throws -> Season {
        guard let url = Bundle.main.url(forResource: "Season01", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let season = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
        guard season.chapters.allSatisfy({ !$0.pages.isEmpty }),
              Set(season.chapters.map(\.id)).count == season.chapters.count else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return season
    }
}

@MainActor @Observable
final class FocusStore {
    private let context: ModelContext
    private(set) var active: FocusSession?
    private(set) var history: [FocusSession] = []
    var errorMessage: String?
    var showReward = false
    var fragments: Int { history.count }

    init(_ context: ModelContext) throws {
        self.context = context
        let sessions = try context.fetch(FetchDescriptor<FocusSession>(
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        ))
        history = sessions.filter(\.completed)
        active = sessions.first { !$0.completed }
    }

    // Each saved completion is exactly one fragment. No separate balance to update.
    func start(goal: String, duration: TimeInterval, now: Date = .now) {
        guard active == nil, duration > 0 else { return }
        let session = FocusSession(goal: goal, start: now, duration: duration)
        context.insert(session)
        if save() {
            active = session
            showReward = false
        }
    }

    func refresh(now: Date = .now) {
        guard let session = active, now >= session.endsAt else { return }
        session.completed = true
        if save() {
            history.insert(session, at: 0)
            active = nil
            showReward = true
        }
    }

    func abandon(now: Date = .now) {
        guard let session = active else { return }
        guard now < session.endsAt else { refresh(now: now); return }
        context.delete(session)
        if save() { active = nil }
    }

    private func save() -> Bool {
        do {
            try context.save()
            return true
        } catch {
            context.rollback()
            errorMessage = "無法儲存專注紀錄，請檢查裝置空間後再試。"
            return false
        }
    }
}

enum Reminder {
    static func schedule(_ session: FocusSession) async throws {
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = "Aoi With You"
        content.body = "這一輪完成了，回來看看葵吧。"
        content.sound = .default
        let seconds = session.endsAt.timeIntervalSinceNow
        guard seconds > 1 else { return }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let id = session.id.uuidString
        try await center.add(.init(identifier: id, content: content, trigger: trigger))
        if Task.isCancelled { center.removePendingNotificationRequests(withIdentifiers: [id]) }
    }
}
