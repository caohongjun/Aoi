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
        XCTAssertEqual(frames.first!.pose, frames.last!.pose)
        let changes = zip(frames, frames.dropFirst()).compactMap { before, after in
            before.pose == after.pose ? nil : after.pose
        }
        XCTAssertEqual(changes, [.blink, .idle, .blink, .turn, .drawing, .turn, .blink, .idle, .blink, .idle])
        XCTAssertTrue(frames.contains { $0.pose == .drawing && $0.lift == 0 })
        for frame in frames {
            if frame.lift == 0 {
                XCTAssertEqual(frame.pose, .drawing)
                XCTAssertEqual(frame.tip, AoiMotion.ink(frame.stroke))
            }
            let tip = AoiMotion.pencil.applying(frame.handTransform)
            XCTAssertEqual(tip.x, frame.tip.x, accuracy: 0.001)
            XCTAssertEqual(tip.y, frame.tip.y, accuracy: 0.001)
            let cap = CGPoint(x: 238, y: 773).applying(frame.handTransform)
            XCTAssertEqual(hypot(cap.x - tip.x, cap.y - tip.y), hypot(68.0, 199.0), accuracy: 0.001)
        }
        for (previous, current) in zip(frames, frames.dropFirst()) {
            XCTAssertLessThan(hypot(previous.tip.x - current.tip.x, previous.tip.y - current.tip.y), 3)
        }
    }

    func testLongFocusGlance() {
        var previous = AoiMotion(time: 0, mode: .working, elapsed: 0)
        for frame in 1...4800 {
            let t = Double(frame) / 30
            let current = AoiMotion(time: t, mode: .working, elapsed: t)
            if current.pose != .drawing { XCTAssertEqual(current.lift, 1) }
            XCTAssertLessThan(hypot(previous.tip.x - current.tip.x, previous.tip.y - current.tip.y), 3)
            previous = current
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

    func testStoryProgressAndRewards() throws {
        let season = try Season.load()
        XCTAssertNil(season.newlyUnlocked(at: 0))
        for count in 0...25 {
            let required = [3, 8, 15, 24]
            XCTAssertEqual(season.nextChapter(after: count)?.required, required.first { $0 > count })
            XCTAssertEqual(season.newlyUnlocked(at: count)?.required, required.contains(count) ? count : nil)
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
            let turn = try XCTUnwrap(UIImage(named: outfit == .ivory ? "AoiTurn" : "TealTurn"))
            XCTAssertEqual(reference.size, turn.size)
            XCTAssertNotNil(AoiArtwork(teal: outfit == .teal) { UIImage(named: $0)?.cgImage })
            for pose in [AoiPose.idle, .drawing] {
                let image = try XCTUnwrap(UIImage(named: outfit.asset(pose)))
                XCTAssertEqual(image.size, reference.size)
            }
        }
    }
}
