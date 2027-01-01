import XCTest

final class HomeTests: XCTestCase {
    @MainActor
    func testPreviewAndToggle() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"]
        app.launch()
        XCTAssertTrue(app.buttons["motionPreview"].waitForExistence(timeout: 15))
        app.buttons["motionPreview"].tap()
        XCTAssertTrue(app.buttons["switchMotion"].waitForExistence(timeout: 5))
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "Live2DPreview"
        preview.lifetime = .keepAlways
        add(preview)
        app.buttons["海藍上衣"].tap()
        Thread.sleep(forTimeInterval: 2.5)
        XCTAssertFalse(app.staticTexts["模型暫時無法載入，已切回立繪。"].exists)
        let working = XCTAttachment(screenshot: app.screenshot())
        working.name = "TealDrawingPreview"
        working.lifetime = .keepAlways
        add(working)
        app.buttons["米白針織衫"].tap()
        app.buttons["switchMotion"].tap()
        waitUntilDismissed(app.buttons["switchMotion"])
        XCTAssertTrue(app.buttons["start"].exists)
        let home = XCTAttachment(screenshot: app.screenshot())
        home.name = "StudioHome"
        home.lifetime = .keepAlways
        add(home)
        app.buttons["motionPreview"].tap()
        XCTAssertTrue(app.buttons["switchMotion"].waitForExistence(timeout: 5))
        app.buttons["switchMotion"].tap()
        waitUntilDismissed(app.buttons["switchMotion"])
        XCTAssertTrue(app.buttons["記憶碎片 0"].exists)
    }

    @MainActor
    private func waitUntilDismissed(_ element: XCUIElement) {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        wait(for: [gone], timeout: 6)
    }

    @MainActor
    func testReadAndDress() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"]
        app.launch()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 15))
        app.buttons["故事"].tap()
        XCTAssertTrue(app.buttons["s01.01"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["s01.01"].isEnabled)
        app.buttons["s01.prologue"].tap()
        app.buttons["下一頁"].tap()
        app.buttons["稍後再讀"].tap()
        waitUntilDismissed(app.buttons["稍後再讀"])
        app.buttons["s01.prologue"].tap()
        XCTAssertTrue(app.staticTexts["試讀  ·  2 / 3"].waitForExistence(timeout: 5))
        app.buttons["下一頁"].tap()
        app.buttons["讀完了"].tap()
        waitUntilDismissed(app.buttons["讀完了"])
        XCTAssertTrue(app.buttons["s01.prologue"].label.contains("重讀"))
        app.buttons["關閉"].tap()
        waitUntilDismissed(app.buttons["關閉"])
        app.buttons["衣櫃"].tap()
        XCTAssertTrue(app.buttons["outfit.teal"].waitForExistence(timeout: 5))
        app.buttons["outfit.teal"].tap()
        XCTAssertTrue(app.buttons["outfit.teal"].isSelected)
        app.buttons["關閉"].tap()
        waitUntilDismissed(app.buttons["關閉"])
        app.buttons["衣櫃"].tap()
        XCTAssertTrue(app.buttons["outfit.teal"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["outfit.teal"].isSelected)
        app.buttons["outfit.ivory"].tap()
        app.buttons["關閉"].tap()
        waitUntilDismissed(app.buttons["關閉"])
        app.buttons["聊天"].firstMatch.tap()
        app.buttons["我想讀點書"].tap()
        app.buttons["設為這次目標"].tap()
        waitUntilDismissed(app.buttons["關閉"])
        XCTAssertEqual(app.textFields["goal"].value as? String, "讀書")
    }
    @MainActor
    func testHomeAndCompletion() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-short-session"]
        app.launch()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 15))
        for name in ["聊天", "故事", "衣櫃", "設定"] {
            app.buttons[name].firstMatch.tap()
            let close = app.buttons["關閉"]
            XCTAssertTrue(close.waitForExistence(timeout: 4))
            close.tap()
        }
        app.buttons["start"].tap()
        XCTAssertTrue(app.buttons["stop"].waitForExistence(timeout: 4))
        let drawing = XCTAttachment(screenshot: app.screenshot())
        drawing.name = "AoiFocus"
        drawing.lifetime = .keepAlways
        add(drawing)
        let reward = app.buttons["收下碎片"]
        XCTAssertTrue(reward.waitForExistence(timeout: 12))
        reward.tap()
        app.buttons["日記"].tap()
        XCTAssertTrue(app.staticTexts["一起專注"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testEarnAndReadFirstChapter() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-short-session"]
        app.launch()
        for needed in [2, 1] {
            XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 15))
            app.buttons["start"].tap()
            XCTAssertTrue(app.staticTexts["再收集 \(needed) 枚就能解鎖下一章"].waitForExistence(timeout: 12))
            app.buttons["收下碎片"].tap()
            waitUntilDismissed(app.buttons["收下碎片"])
        }
        app.buttons["start"].tap()
        let read = app.buttons["readUnlocked"]
        XCTAssertTrue(read.waitForExistence(timeout: 12))
        let unlock = XCTAttachment(screenshot: app.screenshot())
        unlock.name = "FirstUnlock"
        unlock.lifetime = .keepAlways
        add(unlock)
        read.tap()
        XCTAssertTrue(app.staticTexts["一起的痕跡"].waitForExistence(timeout: 5))
        app.buttons["稍後再讀"].tap()
        waitUntilDismissed(app.buttons["稍後再讀"])
        XCTAssertTrue(app.buttons["記憶碎片 3"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testAbandonDoesNotWriteJournal() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"]
        app.launch()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 15))
        app.textFields["goal"].tap()
        app.textFields["goal"].typeText("Sketch\n")
        app.buttons["start"].tap()
        app.buttons["stop"].tap()
        app.buttons["結束專注"].tap()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["goal"].value as? String, "Sketch")
        app.buttons["日記"].tap()
        XCTAssertTrue(app.staticTexts["完成第一次專注後，這裡會記下你和葵一起度過的時間。"].waitForExistence(timeout: 5))
    }
}
