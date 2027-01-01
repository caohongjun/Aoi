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
        XCTAssertEqual(frames.first!.focus, frames.last!.focus, accuracy: 0.0001)
        XCTAssertEqual(frames.first!.eyeOpen, frames.last!.eyeOpen)
        XCTAssertTrue(frames.contains { $0.eyeOpen < 0.05 })
        XCTAssertTrue(frames.contains { $0.eyeOpen > 0.2 && $0.eyeOpen < 0.8 })
        XCTAssertTrue(frames.contains { $0.focus == 1 && $0.lift == 0 })
        for frame in frames where frame.lift == 0 {
            XCTAssertEqual(frame.focus, 1)
            XCTAssertEqual(frame.tip, AoiMotion.ink(frame.stroke))
        }
        for (previous, current) in zip(frames, frames.dropFirst()) {
            XCTAssertLessThan(abs(previous.focus - current.focus), 0.08)
            XCTAssertLessThan(hypot(previous.tip.x - current.tip.x, previous.tip.y - current.tip.y), 3)
        }
    }

    func testMocRig() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "Aoi", withExtension: "moc3", subdirectory: "Live2D"))
        let bytes = try Data(contentsOf: url)
        XCTAssertNil(bytes.prefix(32).withUnsafeBytes { aoiCreate($0.baseAddress, $0.count) })
        let model = try XCTUnwrap(bytes.withUnsafeBytes { aoiCreate($0.baseAddress, $0.count) })
        defer { aoiDestroy(model) }
        XCTAssertGreaterThanOrEqual(aoiMeshCount(model), 9)
        XCTAssertEqual(aoiParameter(model, "Unknown"), -1)
        func snapshot() -> [Float] {
            var out = [Float]()
            for i in 0..<aoiMeshCount(model) {
                let mesh = aoiMesh(model, i)
                out.append(mesh.opacity)
                out.append(contentsOf: UnsafeBufferPointer(start: mesh.positions, count: Int(mesh.vertexCount)*2))
            }
            return out
        }
        for name in ["ParamFocus","ParamBreath","ParamHairFront","ParamEyeBallY",
                     "ParamEyeLOpen","ParamEyeROpen","ParamPenX","ParamPenY","ParamStroke","ParamInk"] {
            let id = aoiParameter(model, name)
            XCTAssertGreaterThanOrEqual(id, 0)
            aoiSet(model, id, -100)
            aoiUpdate(model)
            let low = snapshot()
            aoiSet(model, id, 100)
            aoiUpdate(model)
            XCTAssertFalse(low == snapshot(), "Unbound parameter: " + name)
        }
    }

    func testLongFocusGlance() {
        var previous = AoiMotion(time: 0, mode: .working, elapsed: 0)
        for frame in 1...4800 {
            let t = Double(frame) / 30
            let current = AoiMotion(time: t, mode: .working, elapsed: t)
            if current.focus < 0.99 { XCTAssertEqual(current.lift, 1) }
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
            let name = outfit == .ivory ? "Aoi" : "Teal"
            XCTAssertNotNil(Bundle.main.url(forResource: name, withExtension: "model3.json", subdirectory: "Live2D"))
            for pose in [AoiPose.idle, .drawing] {
                let image = try XCTUnwrap(UIImage(named: outfit.asset(pose)))
                XCTAssertEqual(image.size, reference.size)
            }
        }
    }
}
