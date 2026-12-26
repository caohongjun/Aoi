import SwiftData
import UIKit
import AVFoundation
import XCTest
@testable import Aoi

@MainActor
final class FocusTests: XCTestCase {
    func testPreviewLoop() throws {
        XCTAssertNotNil(UIImage(named: "EmptyStudio"))
        let frames = (0...360).map { frame -> AoiMotion in
            let time = Double(frame) / 30
            return AoiMotion(time: time, mode: .preview, elapsed: time)
        }
        XCTAssertEqual(frames.first!.tip, frames.last!.tip)
        XCTAssertEqual(frames.first!.breath, frames.last!.breath, accuracy: 0.0001)
        XCTAssertTrue(frames.contains { $0.openness < 0.05 })
        XCTAssertTrue(frames.contains { $0.gaze > 0.9 && $0.nod < 0.1 })
        XCTAssertTrue(frames.contains { $0.nod == 1 && $0.lift == 0 })
        for frame in frames where frame.lift == 0 {
            XCTAssertEqual(frame.tip, AoiMotion.ink(frame.stroke))
        }
        for (previous, current) in zip(frames, frames.dropFirst()) {
            XCTAssertLessThan(abs(previous.nod - current.nod), 0.06)
            XCTAssertLessThan(hypot(previous.tip.x - current.tip.x, previous.tip.y - current.tip.y), 14)
        }
    }

    private let start = Date(timeIntervalSince1970: 1700000000)

    private func database() throws -> ModelContainer {
        try ModelContainer(for: FocusSession.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    func testRelaunchAndLateSettlementOnlyOnce() throws {
        let db = try database()
        let first = try FocusStore(db.mainContext)
        first.start(goal: "  畫一朵花 ", duration: 1500, now: start)
        first.start(goal: "duplicate", duration: 10, now: start)
        let resumed = try FocusStore(ModelContext(db))
        XCTAssertEqual(resumed.active?.remaining(at: start.addingTimeInterval(1499.6)), 1)
        resumed.refresh(now: start.addingTimeInterval(1499.9))
        XCTAssertEqual(resumed.fragments, 0)
        resumed.refresh(now: start.addingTimeInterval(2400))
        resumed.refresh(now: start.addingTimeInterval(2500))
        XCTAssertTrue(resumed.showReward)
        let next = try FocusStore(ModelContext(db))
        XCTAssertNil(next.active)
        XCTAssertEqual(next.fragments, 1)
        XCTAssertEqual(next.history.first?.goal, "畫一朵花")
        XCTAssertFalse(next.showReward)
    }

    func testAbandonAndExactDeadline() throws {
        let db = try database()
        let store = try FocusStore(db.mainContext)
        store.start(goal: "", duration: 1500, now: start)
        store.abandon(now: start.addingTimeInterval(30))
        store.refresh(now: start.addingTimeInterval(1500))
        XCTAssertEqual(store.fragments, 0)
        XCTAssertNil(try FocusStore(ModelContext(db)).active)
        store.start(goal: "", duration: 1500, now: start)
        store.abandon(now: start.addingTimeInterval(1500))
        XCTAssertEqual(store.fragments, 1)
    }

    func testBundledSeason() throws {
        let season = try Season.load()
        XCTAssertEqual(season.chapters.map(\.required), [0, 3, 8, 15, 24])
        XCTAssertEqual(Set(season.chapters.map(\.id)).count, season.chapters.count)
        XCTAssertFalse(season.choices.isEmpty)
        for chapter in season.chapters {
            XCTAssertFalse(chapter.pages.isEmpty)
            XCTAssertFalse(chapter.unlocked(with: chapter.required - 1))
            XCTAssertTrue(chapter.unlocked(with: chapter.required))
        }
    }

    func testAmbientLoop() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "Surf", withExtension: "wav"))
        let player = try AVAudioPlayer(contentsOf: url)
        XCTAssertEqual(player.duration, 17, accuracy: 0.01)
    }

    func testBothPosesAvailable() throws {
        let reference = try XCTUnwrap(UIImage(named: "AoiBlink"))
        for outfit in Outfit.allCases {
            for pose in [AoiPose.idle, .drawing] {
                let image = try XCTUnwrap(UIImage(named: outfit.asset(pose)))
                XCTAssertEqual(image.size, reference.size)
            }
        }
    }
}
