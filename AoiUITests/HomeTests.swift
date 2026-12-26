import XCTest

final class HomeTests: XCTestCase {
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
    func testAbandonDoesNotWriteJournal() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"]
        app.launch()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 15))
        app.buttons["start"].tap()
        app.buttons["stop"].tap()
        app.buttons["結束專注"].tap()
        XCTAssertTrue(app.buttons["start"].waitForExistence(timeout: 5))
        app.buttons["日記"].tap()
        XCTAssertTrue(app.staticTexts["完成第一次專注後，這裡會記下你和葵一起度過的時間。"].waitForExistence(timeout: 5))
    }
}
