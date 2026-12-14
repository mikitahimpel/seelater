import XCTest

/// Launches the built app in the simulator: a fresh install opens on the sign-in screen, which
/// also proves the Info.plist configuration and the packages load. Signing in itself needs a real
/// passkey (or Google account) and a signed build; apps/ios/README.md lists it under the checks by
/// hand. The screen is kept as a screenshot attachment in light and dark mode: it is dark in both.
@MainActor
final class StashUITests: XCTestCase {
    /// Long enough for a cold launch on a busy simulator.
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
            // The drifting rings keep the app from ever being idle, which XCTest waits for.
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
