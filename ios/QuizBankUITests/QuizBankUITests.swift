import XCTest

@MainActor
final class QuizBankUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app.launchEnvironment["QUIZ_TEST_STORE"] = UUID().uuidString
        app.launch()
    }

    private func tap(_ id: String) {
        let button = app.buttons[id]
        XCTAssertTrue(button.waitForExistence(timeout: 8), id)
        button.tap()
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testResumeAndReview() {
        tap("bank-c")
        tap("all-questions")
        tap("favorite")
        tap("option-1")
        XCTAssertTrue(app.staticTexts["正确答案 A  ·  已加入错题"].waitForExistence(timeout: 4))
        capture("答题反馈")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["hero-action"].waitForExistence(timeout: 8))
        capture("续练首页")
        tap("hero-action")
        XCTAssertTrue(app.staticTexts["2 / 10"].waitForExistence(timeout: 4))
        tap("exit")
        app.tabBars.buttons["错题"].tap()
        tap("练习 1 题")
        tap("option-0")
        tap("next")
        XCTAssertTrue(app.staticTexts["本轮完成"].waitForExistence(timeout: 4))
        tap("再来一轮")
        tap("option-0")
        tap("next")
        tap("结束练习")
        XCTAssertTrue(app.staticTexts["暂无待复习题目"].waitForExistence(timeout: 4))
        app.buttons["已掌握"].tap()
        tap("恢复")
        app.tabBars.buttons["练习"].tap()
        tap("我的收藏")
        XCTAssertTrue(app.buttons["练习 1 题"].waitForExistence(timeout: 4))
    }

    func testViewAnswer() {
        tap("bank-c")
        tap("topic-循环结构")
        tap("查看答案")
        XCTAssertTrue(app.staticTexts["正确答案 A  ·  查看答案，不计分"].waitForExistence(timeout: 5))
        tap("next")
        XCTAssertTrue(app.staticTexts["查看答案 1 题 · 不计分"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["客观题答对 0 / 1 题"].exists)
        XCTAssertTrue(app.staticTexts["本轮错题 0 道"].exists)
    }

    func testReadingPosition() {
        tap("bank-english3")
        tap("topic-阅读理解")
        let passage = app.scrollViews["passage"]
        XCTAssertTrue(passage.waitForExistence(timeout: 5))
        let text = passage.staticTexts.firstMatch
        let start = text.frame.minY
        passage.swipeUp()
        let offset = text.frame.minY
        XCTAssertLessThan(offset, start - 20)
        tap("option-2")
        tap("next")
        XCTAssertTrue(app.staticTexts["2 / 50"].waitForExistence(timeout: 5))
        XCTAssertEqual(text.frame.minY, offset, accuracy: 4)
    }

    func testTranslationAndLibrary() {
        tap("bank-english3")
        tap("all-questions")
        tap("看参考译文")
        tap("option-0")
        tap("next")
        XCTAssertTrue(app.staticTexts["2 / 215"].waitForExistence(timeout: 4))
        tap("exit")
        app.tabBars.buttons["题库"].tap()
        tap("检查并更新")
        XCTAssertTrue(app.staticTexts["已是最新"].firstMatch.waitForExistence(timeout: 25))
        capture("题库")
    }
}
