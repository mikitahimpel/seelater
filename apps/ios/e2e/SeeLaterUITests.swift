import XCTest

@MainActor
final class SeeLaterUITests: XCTestCase {
    private static let launchTimeout: TimeInterval = 30

    override func setUp() async throws {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        XCUIDevice.shared.appearance = .light
    }

    func testAFreshInstallOpensOnSignIn() {
        for (appearance, name) in [(XCUIDevice.Appearance.light, "light"), (.dark, "dark")] {
            XCUIDevice.shared.appearance = appearance
            let app = XCUIApplication()
            app.launchArguments = ["-still"]
            app.launch()

            let passkey = app.buttons["sign-in"]
            XCTAssertTrue(passkey.waitForExistence(timeout: Self.launchTimeout))
            XCTAssertTrue(passkey.isEnabled)
            XCTAssertTrue(app.buttons["sign-in-google"].isEnabled)
            XCTAssertTrue(app.staticTexts["sign-in-headline"].exists)
            XCTAssertFalse(app.staticTexts["sign-in-error"].exists)

            let screenshot = XCTAttachment(screenshot: app.screenshot())
            screenshot.name = "sign-in-\(name)"
            screenshot.lifetime = .keepAlways
            add(screenshot)
            app.terminate()
        }
    }
}
