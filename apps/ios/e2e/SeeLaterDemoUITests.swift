import XCTest

@MainActor
final class SeeLaterDemoUITests: XCTestCase {
    private static let launchTimeout: TimeInterval = 30
    private static let stepTimeout: TimeInterval = 10
    private static let revealTimeout: TimeInterval = 2

    override func setUp() async throws {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        XCUIDevice.shared.appearance = .light
    }

    func testTheScreensInLightAndDarkMode() {
        for (appearance, name) in [(XCUIDevice.Appearance.light, "light"), (.dark, "dark")] {
            XCUIDevice.shared.appearance = appearance
            let app = launchDemo(appearance == .dark ? ["-dark"] : [])

            let firstPick = element(app, "today-link-4")
            XCTAssertTrue(firstPick.waitForExistence(timeout: Self.launchTimeout))
            XCTAssertTrue(element(app, "account-button").exists)
            keepScreenshot(app, "today-\(name)")

            element(app, "tab-inbox").tap()
            let firstLink = element(app, "link-link-1")
            XCTAssertTrue(firstLink.waitForExistence(timeout: Self.stepTimeout))
            keepScreenshot(app, "inbox-\(name)")

            firstLink.tap()
            let more = element(app, "detail-more")
            XCTAssertTrue(more.waitForExistence(timeout: Self.stepTimeout))
            keepScreenshot(app, "link-detail-\(name)")
            more.tap()
            let openOnLaptop = app.buttons["Open on Work laptop"]
            XCTAssertTrue(openOnLaptop.waitForExistence(timeout: Self.stepTimeout))
            keepScreenshot(app, "link-detail-menu-\(name)")
            openOnLaptop.tap()
            XCTAssertTrue(app.staticTexts["Opening on Work laptop"].waitForExistence(
                timeout: Self.stepTimeout
            ))
            keepScreenshot(app, "link-detail-sent-\(name)")
            app.navigationBars.buttons.firstMatch.tap()
            XCTAssertTrue(firstLink.waitForExistence(timeout: Self.stepTimeout))

            element(app, "tab-open-now").tap()
            XCTAssertTrue(element(app, "tab-filters").waitForExistence(timeout: Self.stepTimeout))
            keepScreenshot(app, "open-now-\(name)")

            element(app, "tab-inbox").tap()
            XCTAssertTrue(firstLink.waitForExistence(timeout: Self.stepTimeout))
            let field = revealSearch(app, above: firstLink)
            XCTAssertFalse(element(app, "search-home").exists)
            keepScreenshot(app, "inbox-search-field-\(name)")
            field.tap()
            XCTAssertTrue(element(app, "search-home").waitForExistence(timeout: Self.stepTimeout))
            XCTAssertTrue(element(app, "chip-garden cities").exists)
            keepScreenshot(app, "search-empty-\(name)")
            field.typeText("garden")
            XCTAssertTrue(element(app, "link-link-2").waitForExistence(timeout: Self.stepTimeout))
            keepScreenshot(app, "search-\(name)")

            field.buttons["Clear text"].tap()
            field.typeText("software I saved in the past week on my laptop")
            let chips = element(app, "understood-chips")
            XCTAssertTrue(chips.waitForExistence(timeout: Self.stepTimeout))
            XCTAssertTrue(element(app, "link-link-1").waitForExistence(timeout: Self.stepTimeout))
            keepScreenshot(app, "search-phrase-\(name)")
            let laptopChip = element(app, "understood-chip-Work laptop")
            XCTAssertTrue(laptopChip.exists)
            laptopChip.tap()
            let gone = NSPredicate(format: "exists == false")
            expectation(for: gone, evaluatedWith: laptopChip)
            waitForExpectations(timeout: Self.stepTimeout)
            keepScreenshot(app, "search-phrase-chip-removed-\(name)")

            app.buttons["Close"].firstMatch.tap()
            XCTAssertTrue(firstLink.waitForExistence(timeout: Self.stepTimeout))
            XCTAssertFalse(element(app, "search-results").exists)

            app.terminate()
        }
    }

    func testOpenNowShowsTabsUnderHeadingsAndClosesAGroupWithUndo() {
        let app = launchDemo(["-stand-in-topics", "-long-undo"])
        element(app, "tab-open-now").tap()
        chooseGrouping(app, "Topic")
        let menu = element(app, "group-menu-topic:home renovation")
        XCTAssertTrue(menu.waitForExistence(timeout: Self.launchTimeout))
        let firstTab = app.buttons.matching(
            NSPredicate(format: "label CONTAINS 'Interior wall paint'")
        ).firstMatch
        XCTAssertTrue(firstTab.waitForExistence(timeout: Self.stepTimeout))
        keepScreenshot(app, "open-now-headings")

        let more = element(app, "more-topic:home renovation")
        if more.exists {
            more.tap()
            XCTAssertFalse(app.staticTexts["Show 6 more"].waitForExistence(timeout: Self.revealTimeout))
            keepScreenshot(app, "open-now-group-expanded")
        }

        menu.tap()
        let closeAll = app.buttons["Close all"]
        XCTAssertTrue(closeAll.waitForExistence(timeout: Self.stepTimeout))
        closeAll.tap()
        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: Self.stepTimeout))
        XCTAssertFalse(firstTab.exists)
        keepScreenshot(app, "open-now-close-all-undo")

        undo.tap()
        XCTAssertTrue(firstTab.waitForExistence(timeout: Self.stepTimeout))
    }

    func testOpenNowGroupsByDeviceByDefault() {
        let app = launchDemo(["-long-undo"])
        element(app, "tab-open-now").tap()
        let laptop = element(app, "group-menu-device:device-laptop")
        XCTAssertTrue(laptop.waitForExistence(timeout: Self.launchTimeout))
        XCTAssertTrue(app.staticTexts["Work laptop"].exists)
        XCTAssertTrue(element(app, "group-by-menu").exists)
        XCTAssertTrue(element(app, "more-device:device-laptop").exists)
        keepScreenshot(app, "open-now-by-device")

        let newest = app.buttons.matching(
            NSPredicate(format: "label CONTAINS 'SwiftUI documentation'")
        ).firstMatch
        XCTAssertTrue(newest.exists)

        laptop.tap()
        let closeAll = app.buttons["Close all"]
        XCTAssertTrue(closeAll.waitForExistence(timeout: Self.stepTimeout))
        closeAll.tap()
        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: Self.stepTimeout))
        XCTAssertFalse(newest.exists)
        undo.tap()
        XCTAssertTrue(newest.waitForExistence(timeout: Self.stepTimeout))

        chooseGrouping(app, "Topic")
        XCTAssertFalse(element(app, "group-menu-device:device-laptop").exists)
        chooseGrouping(app, "Device")
        XCTAssertTrue(
            element(app, "group-menu-device:device-laptop").waitForExistence(timeout: Self.stepTimeout)
        )
    }

    private func chooseGrouping(_ app: XCUIApplication, _ option: String) {
        let menu = element(app, "group-by-menu")
        XCTAssertTrue(menu.waitForExistence(timeout: Self.launchTimeout))
        menu.tap()
        let choice = app.buttons[option]
        XCTAssertTrue(choice.waitForExistence(timeout: Self.stepTimeout))
        choice.tap()
    }

    func testOpenNowWithoutTheModelGroupsBySite() {
        let app = launchDemo(["-no-topics"])
        element(app, "tab-open-now").tap()
        chooseGrouping(app, "Topic")
        XCTAssertTrue(
            element(app, "group-menu-site:linenhouse.example")
                .waitForExistence(timeout: Self.launchTimeout)
        )
    }

    func testAMoreLikeThisCardOpensItsLink() {
        let app = launchDemo()
        XCTAssertTrue(element(app, "today-link-4").waitForExistence(timeout: Self.launchTimeout))

        let pick = element(app, "today-link-1")
        XCTAssertTrue(pick.waitForExistence(timeout: Self.stepTimeout))
        pick.tap()
        openRelatedCard(app, "related-link-20")
        XCTAssertTrue(app.staticTexts["Tools that last"].waitForExistence(
            timeout: Self.stepTimeout
        ))
        keepScreenshot(app, "related-opened-from-today")

        for _ in 0..<2 {
            app.navigationBars.buttons.firstMatch.tap()
        }
        element(app, "tab-inbox").tap()
        let first = element(app, "link-link-1")
        XCTAssertTrue(first.waitForExistence(timeout: Self.stepTimeout))
        first.tap()
        openRelatedCard(app, "related-link-20")
        XCTAssertTrue(app.staticTexts["Tools that last"].waitForExistence(
            timeout: Self.stepTimeout
        ))
        openRelatedCard(app, "related-link-21")
        XCTAssertTrue(app.staticTexts["Offline first, in practice"].waitForExistence(
            timeout: Self.stepTimeout
        ))
    }

    func testDoneTakesALinkOutOfToday() {
        let app = launchDemo()
        let firstPick = element(app, "today-link-4")
        XCTAssertTrue(firstPick.waitForExistence(timeout: Self.launchTimeout))
        swipeDone(app, firstPick)

        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: firstPick)
        waitForExpectations(timeout: Self.stepTimeout)
    }

    func testReadingTheDayEndsAllCaughtUp() {
        let app = launchDemo()
        let lead = element(app, "today-link-4")
        XCTAssertTrue(lead.waitForExistence(timeout: Self.launchTimeout))
        lead.swipeDown(velocity: .slow)
        XCTAssertTrue(lead.waitForExistence(timeout: Self.stepTimeout))

        lead.tap()
        XCTAssertTrue(element(app, "detail-more").waitForExistence(timeout: Self.stepTimeout))
        keepScreenshot(app, "today-detail")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(lead.waitForExistence(timeout: Self.stepTimeout))

        let picks = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'today-link-'"))
        for read in 1...2 {
            let pick = picks.firstMatch
            XCTAssertTrue(pick.waitForExistence(timeout: Self.stepTimeout))
            swipeDone(app, pick)
            let progress = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label BEGINSWITH %@", "\(read) of 3 read"))
                .firstMatch
            XCTAssertTrue(progress.waitForExistence(timeout: Self.stepTimeout))
        }
        keepScreenshot(app, "today-progress")
        let last = picks.firstMatch
        XCTAssertTrue(last.waitForExistence(timeout: Self.stepTimeout))
        swipeDone(app, last)

        let caughtUp = element(app, "today-caught-up")
        XCTAssertTrue(caughtUp.waitForExistence(timeout: Self.stepTimeout))
        keepScreenshot(app, "today-caught-up")
        let well = caughtUp.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.3))
        well.press(
            forDuration: 0.05,
            thenDragTo: caughtUp.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.3))
        )
    }

    func testAccountOpensFromTodayWithTheEveningReminder() {
        let app = launchDemo()
        let account = element(app, "account-button")
        XCTAssertTrue(account.waitForExistence(timeout: Self.launchTimeout))
        account.tap()
        let toggle = element(app, "reminder-toggle")
        XCTAssertTrue(toggle.waitForExistence(timeout: Self.launchTimeout))
        XCTAssertFalse(element(app, "reminder-time").exists)
        keepScreenshot(app, "account-reminder")
        keepScreenshot(app, "account-top")
        element(app, "account-done").tap()
        XCTAssertTrue(element(app, "today-link-4").waitForExistence(timeout: Self.stepTimeout))
    }

    func testTheTabBarSwitchesTabsAndHidesOnALinkPage() {
        let app = launchDemo()
        let today = element(app, "tab-today")
        let inbox = element(app, "tab-inbox")
        let openNow = element(app, "tab-open-now")
        XCTAssertTrue(today.waitForExistence(timeout: Self.launchTimeout))
        XCTAssertTrue(today.isSelected)

        openNow.tap()
        XCTAssertTrue(element(app, "tab-filters").waitForExistence(timeout: Self.stepTimeout))
        XCTAssertTrue(openNow.isSelected)

        inbox.tap()
        let firstLink = element(app, "link-link-1")
        XCTAssertTrue(firstLink.waitForExistence(timeout: Self.stepTimeout))
        XCTAssertTrue(inbox.isSelected)

        firstLink.tap()
        XCTAssertTrue(element(app, "detail-more").waitForExistence(timeout: Self.stepTimeout))
        XCTAssertFalse(inbox.isHittable, "the bar hides on a link page")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(firstLink.waitForExistence(timeout: Self.stepTimeout))
        XCTAssertTrue(inbox.waitForExistence(timeout: Self.stepTimeout))
        XCTAssertTrue(inbox.isHittable, "the bar returns with the pop")
    }

    func testThePlusDoesNotChangeTheTab() {
        let app = launchDemo()
        element(app, "tab-inbox").tap()
        element(app, "add-link").tap()
        XCTAssertTrue(app.textFields["add-link-field"].waitForExistence(timeout: Self.stepTimeout))
        app.swipeDown()
        XCTAssertTrue(element(app, "tab-inbox").waitForExistence(timeout: Self.stepTimeout))
        XCTAssertTrue(element(app, "tab-inbox").isSelected)
    }

    func testThePlusSheetSavesALinkIntoTheInbox() {
        let app = launchDemo()
        element(app, "tab-inbox").tap()
        let plus = element(app, "add-link")
        XCTAssertTrue(plus.waitForExistence(timeout: Self.launchTimeout))
        plus.tap()

        let field = app.textFields["add-link-field"]
        XCTAssertTrue(field.waitForExistence(timeout: Self.stepTimeout))
        let save = element(app, "add-link-save")
        XCTAssertFalse(save.isEnabled, "Save waits for a web address")
        field.tap()
        field.typeText("example.com/notes/typed-by-hand")
        XCTAssertTrue(save.isEnabled)
        keepScreenshot(app, "add-link-sheet")
        save.tap()

        let saved = app.buttons.matching(
            NSPredicate(format: "label CONTAINS %@", "Saved just now")
        ).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: Self.stepTimeout))
        XCTAssertFalse(field.exists, "the sheet closes itself")
        keepScreenshot(app, "inbox-after-add")
    }

    func testTheAccountCardCopiesTheConnectorAddress() {
        let app = launchDemo(["-claude-onboarding"])
        let show = element(app, "claude-onboarding-show")
        XCTAssertTrue(show.waitForExistence(timeout: Self.launchTimeout))
        keepScreenshot(app, "claude-onboarding")
        show.tap()
        XCTAssertTrue(element(app, "use-with-claude-card").waitForExistence(
            timeout: Self.stepTimeout
        ))
        XCTAssertTrue(app.staticTexts["https://app.seelater.link/mcp"].exists)
        XCTAssertTrue(app.buttons["Copy"].exists)
        app.buttons["Copy"].tap()
        XCTAssertTrue(app.buttons["Copied"].waitForExistence(timeout: Self.stepTimeout))
        keepScreenshot(app, "account-use-with-claude")
    }

    func testDoneTakesALinkOutOfTheInbox() {
        let app = launchDemo()
        element(app, "tab-inbox").tap()
        let firstLink = element(app, "link-link-1")
        XCTAssertTrue(firstLink.waitForExistence(timeout: Self.launchTimeout))
        swipeDone(app, firstLink)

        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: firstLink)
        waitForExpectations(timeout: Self.stepTimeout)
    }

    func testDeleteOffersUndoThatBringsTheLinkBack() {
        let app = launchDemo(["-long-undo"])
        element(app, "tab-inbox").tap()
        let firstLink = element(app, "link-link-1")
        XCTAssertTrue(firstLink.waitForExistence(timeout: Self.launchTimeout))

        firstLink.press(forDuration: 1)
        let delete = app.buttons["Delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: Self.stepTimeout))
        delete.tap()

        let undo = element(app, "undo-delete")
        XCTAssertTrue(undo.waitForExistence(timeout: Self.stepTimeout))
        keepScreenshot(app, "inbox-undo")
        XCTAssertFalse(firstLink.exists)
        undo.tap()
        XCTAssertTrue(firstLink.waitForExistence(timeout: Self.stepTimeout))
    }

    func testASpaceKeepsTheInboxToItsLinks() {
        let app = launchDemo()
        element(app, "tab-inbox").tap()
        XCTAssertTrue(element(app, "link-link-1").waitForExistence(timeout: Self.launchTimeout))

        element(app, "feed-menu").tap()
        let space = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Space'")).firstMatch
        XCTAssertTrue(space.waitForExistence(timeout: Self.stepTimeout))
        keepScreenshot(app, "inbox-menu")
        space.tap()
        let work = app.buttons["Work"]
        XCTAssertTrue(work.waitForExistence(timeout: Self.stepTimeout))
        work.tap()

        XCTAssertTrue(element(app, "link-link-3").waitForExistence(timeout: Self.stepTimeout))
        let readingLink = element(app, "link-link-1")
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: readingLink)
        waitForExpectations(timeout: Self.stepTimeout)
        keepScreenshot(app, "inbox-space")
    }

    func testEditChangesTheTagsOnTheLinksScreen() {
        let app = launchDemo()
        element(app, "tab-inbox").tap()
        let firstLink = element(app, "link-link-1")
        XCTAssertTrue(firstLink.waitForExistence(timeout: Self.launchTimeout))
        firstLink.tap()

        let more = element(app, "detail-more")
        XCTAssertTrue(more.waitForExistence(timeout: Self.stepTimeout))
        more.tap()
        let edit = element(app, "detail-edit")
        XCTAssertTrue(edit.waitForExistence(timeout: Self.stepTimeout))
        edit.tap()
        let newTag = element(app, "edit-new-tag")
        XCTAssertTrue(newTag.waitForExistence(timeout: Self.stepTimeout))
        keepScreenshot(app, "link-edit")
        newTag.tap()
        newTag.typeText("Slow")
        element(app, "edit-save").tap()

        let tags = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'slow'"))
            .firstMatch
        XCTAssertTrue(tags.waitForExistence(timeout: Self.stepTimeout))
        let done = element(app, "detail-done")
        XCTAssertTrue(done.waitForExistence(timeout: Self.stepTimeout))
        done.tap()
        XCTAssertTrue(app.buttons["Back to Inbox"].waitForExistence(timeout: Self.stepTimeout))
        keepScreenshot(app, "link-detail-done")
    }

    private func swipeDone(_ app: XCUIApplication, _ row: XCUIElement) {
        row.swipeRight()
        let revealedDone = app.buttons["Done"]
        if row.exists, revealedDone.waitForExistence(timeout: Self.revealTimeout) {
            revealedDone.tap()
        }
    }

    private func launchDemo(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"] + arguments
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func openRelatedCard(_ app: XCUIApplication, _ identifier: String) {
        let header = app.staticTexts["More like this"]
        XCTAssertTrue(header.waitForExistence(timeout: Self.stepTimeout), "no More like this")
        app.swipeUp()
        let card = element(app, identifier)
        XCTAssertTrue(card.waitForExistence(timeout: Self.stepTimeout), "\(identifier) is missing")
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
    }

    /// Inbox's search sits in the navigation bar's drawer, which the system tucks away once the
    /// list has moved (after a pop, for one); pulling the list down shows it again.
    private func revealSearch(_ app: XCUIApplication, above row: XCUIElement) -> XCUIElement {
        let field = app.searchFields.firstMatch
        let isShown = field.waitForExistence(timeout: Self.revealTimeout)
        if !isShown {
            row.swipeDown()
        }
        XCTAssertTrue(field.waitForExistence(timeout: Self.stepTimeout), "no search field")
        return field
    }

    private func keepScreenshot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
