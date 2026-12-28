import XCTest

@MainActor
final class SeeLaterDetailBarUITests: XCTestCase {
    private static let launchTimeout: TimeInterval = 30
    private static let stepTimeout: TimeInterval = 10
    private static let backSwipeCycles = 4

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testTodayKeepsItsButtonsAfterACancelledBackSwipe() {
        let app = launchDemo()
        let pick = element(app, "today-link-4")
        XCTAssertTrue(pick.waitForExistence(timeout: Self.launchTimeout))
        pick.tap()
        assertDetailButtons(app)

        cancelBackSwipe(app)
        assertDetailButtons(app)

        completeBackSwipe(app)
        XCTAssertTrue(pick.waitForExistence(timeout: Self.stepTimeout))
        XCTAssertTrue(pick.isHittable, "Today is back after the swipe")
        assertRootHeader(app)
    }

    func testTodayHeaderIsBackAfterTheBackButton() {
        let app = launchDemo()
        let pick = element(app, "today-link-4")
        XCTAssertTrue(pick.waitForExistence(timeout: Self.launchTimeout))
        pick.tap()
        assertDetailButtons(app)

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(pick.waitForExistence(timeout: Self.stepTimeout))
        assertRootHeader(app)
    }

    func testTodayHeaderIsBackAfterAZoomDismiss() {
        let app = launchDemo()
        let pick = element(app, "today-link-4")
        XCTAssertTrue(pick.waitForExistence(timeout: Self.launchTimeout))
        pick.tap()
        assertDetailButtons(app)

        pullDownToDismiss(app)
        XCTAssertTrue(pick.waitForExistence(timeout: Self.stepTimeout))
        assertRootHeader(app)
    }

    func testInboxKeepsItsButtonsAcrossRepeatedBackSwipes() {
        let app = launchDemo()
        element(app, "tab-inbox").tap()
        let link = element(app, "link-link-1")
        XCTAssertTrue(link.waitForExistence(timeout: Self.launchTimeout))

        for _ in 0..<Self.backSwipeCycles {
            link.tap()
            assertDetailButtons(app)
            cancelBackSwipe(app)
            assertDetailButtons(app)
            completeBackSwipe(app)
            XCTAssertTrue(link.waitForExistence(timeout: Self.stepTimeout))
        }
    }

    func testEveryRootKeepsItsTitleAndButtonsInTheNavigationBar() {
        let app = launchDemo()
        XCTAssertTrue(element(app, "today-link-4").waitForExistence(timeout: Self.launchTimeout))
        assertRootHeader(app)

        element(app, "tab-inbox").tap()
        let inbox = app.navigationBars["Inbox"]
        XCTAssertTrue(inbox.waitForExistence(timeout: Self.stepTimeout))
        XCTAssertTrue(inbox.buttons["Show"].exists, "the feed menu is not in the bar")
        assertRootHeader(app)

        element(app, "tab-open-now").tap()
        XCTAssertTrue(app.navigationBars["Open now"].waitForExistence(timeout: Self.stepTimeout))
    }

    func testInboxHeaderIsBackAfterTheBackButtonAndAZoomDismiss() {
        let app = launchDemo()
        element(app, "tab-inbox").tap()
        let link = element(app, "link-link-1")
        XCTAssertTrue(link.waitForExistence(timeout: Self.launchTimeout))

        link.tap()
        assertDetailButtons(app)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(link.waitForExistence(timeout: Self.stepTimeout))
        assertRootHeader(app)

        link.tap()
        assertDetailButtons(app)
        pullDownToDismiss(app)
        XCTAssertTrue(link.waitForExistence(timeout: Self.stepTimeout))
        assertRootHeader(app)
    }

    private func assertDetailButtons(_ app: XCUIApplication, line: UInt = #line) {
        let more = element(app, "detail-more")
        XCTAssertTrue(more.waitForExistence(timeout: Self.stepTimeout), "no ... menu", line: line)
        XCTAssertTrue(more.isHittable, "the ... menu is not hittable", line: line)
        let back = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: Self.stepTimeout), "no Back", line: line)
        XCTAssertTrue(back.isHittable, "Back is not hittable", line: line)
    }

    /// The root's title and buttons belong to the system navigation bar, which carries them
    /// through every push and pop. A header drawn outside the bar has to be hidden and shown by
    /// hand, and snaps in or out on the first frame of the transition.
    private func assertRootHeader(_ app: XCUIApplication, line: UInt = #line) {
        let account = app.navigationBars.buttons["Account"]
        XCTAssertTrue(account.waitForExistence(timeout: Self.stepTimeout), "no header", line: line)
        XCTAssertTrue(account.isHittable, "the header is not back", line: line)
    }

    private func pullDownToDismiss(_ app: XCUIApplication) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0)
    }

    private func cancelBackSwipe(_ app: XCUIApplication) {
        dragFromLeftEdge(app, to: 0.25)
    }

    private func completeBackSwipe(_ app: XCUIApplication) {
        dragFromLeftEdge(app, to: 0.9)
    }

    private func dragFromLeftEdge(_ app: XCUIApplication, to fraction: CGFloat) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.0, dy: 0.5))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: fraction, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.4)
    }

    private func launchDemo() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-still"]
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
}
