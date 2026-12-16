import XCTest

/// Launches the built app on its demo session (`-demo`: invented links and tabs, signed in, no
/// server) and walks Today, the Inbox, a link's screen, Open now and search in light and dark
/// mode. Each screen is kept as a screenshot attachment of the test result; apps/ios/README.md
/// says how to export them.
@MainActor
final class StashDemoUITests: XCTestCase {
    /// Long enough for a cold launch on a busy simulator.
    private static let launchTimeout: TimeInterval = 30
    /// Long enough for a screen change or a search to finish.
    private static let stepTimeout: TimeInterval = 10
    /// How long to look for a revealed swipe action before deciding the swipe went all the way.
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

            // The app opens on Today: the digest's highlight first, then the Inbox's newest.
            let firstPick = element(app, "today-link-4")
            XCTAssertTrue(firstPick.waitForExistence(timeout: Self.launchTimeout))
            XCTAssertTrue(element(app, "account-button").exists)
            keepScreenshot(app, "today-\(name)")

            app.tabBars.buttons["Inbox"].tap()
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

            app.tabBars.buttons["Open now"].tap()
            XCTAssertTrue(element(app, "tab-filters").waitForExistence(timeout: Self.stepTimeout))
            keepScreenshot(app, "open-now-\(name)")

            // Search is the Inbox's field: empty, the Inbox itself; focused, the place to start.
            app.tabBars.buttons["Inbox"].tap()
            let field = element(app, "search-field")
            XCTAssertTrue(field.waitForExistence(timeout: Self.stepTimeout))
            XCTAssertTrue(firstLink.waitForExistence(timeout: Self.stepTimeout))
            XCTAssertFalse(element(app, "search-home").exists)
            keepScreenshot(app, "inbox-search-field-\(name)")
            field.tap()
            XCTAssertTrue(element(app, "search-home").waitForExistence(timeout: Self.stepTimeout))
            XCTAssertTrue(element(app, "chip-garden cities").exists)
            keepScreenshot(app, "search-empty-\(name)")
            field.typeText("garden")
            XCTAssertTrue(element(app, "link-link-2").waitForExistence(timeout: Self.stepTimeout))
            keepScreenshot(app, "search-\(name)")

            // A phrase in plain words: the demo's scripted reading gives chips, each removable.
            element(app, "search-clear").tap()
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

            // Cancel brings the Inbox back.
            element(app, "search-cancel").tap()
            XCTAssertTrue(firstLink.waitForExistence(timeout: Self.stepTimeout))
            XCTAssertFalse(element(app, "search-results").exists)

            app.terminate()
        }
    }

    /// Open now shows each group's tabs under its heading; a long group opens in place, Close all
    /// from the heading's menu hides a group's tabs, and Undo brings them back.
    func testOpenNowShowsTabsUnderHeadingsAndClosesAGroupWithUndo() {
        let app = launchDemo(["-stand-in-topics", "-long-undo"])
        app.tabBars.buttons["Open now"].tap()
        chooseGrouping(app, "Topic")
        let menu = element(app, "group-menu-topic:home renovation")
        XCTAssertTrue(menu.waitForExistence(timeout: Self.launchTimeout))
        // The tabs are on screen without tapping anything.
        let firstTab = app.buttons.matching(
            NSPredicate(format: "label CONTAINS 'Farba do'")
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

    /// Open now starts grouped by device, newest tabs first; the Group by menu switches to topics,
    /// a device's heading menu closes its tabs, and Undo brings them back.
    func testOpenNowGroupsByDeviceByDefault() {
        let app = launchDemo(["-long-undo"])
        app.tabBars.buttons["Open now"].tap()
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
        // The choice is kept while the app runs; it comes back to Device the same way.
        chooseGrouping(app, "Device")
        XCTAssertTrue(
            element(app, "group-menu-device:device-laptop").waitForExistence(timeout: Self.stepTimeout)
        )
    }

    /// Picks `option` (Device or Topic) in the Group by menu over Open now's list.
    private func chooseGrouping(_ app: XCUIApplication, _ option: String) {
        let menu = element(app, "group-by-menu")
        XCTAssertTrue(menu.waitForExistence(timeout: Self.launchTimeout))
        menu.tap()
        let choice = app.buttons[option]
        XCTAssertTrue(choice.waitForExistence(timeout: Self.stepTimeout))
        choice.tap()
    }

    /// Without the model the groups are the sites.
    func testOpenNowWithoutTheModelGroupsBySite() {
        let app = launchDemo(["-no-topics"])
        app.tabBars.buttons["Open now"].tap()
        chooseGrouping(app, "Topic")
        XCTAssertTrue(
            element(app, "group-menu-site:cosstore.example")
                .waitForExistence(timeout: Self.launchTimeout)
        )
    }

    /// A More like this card opens that link's page, from the Inbox and from a Today pick.
    func testAMoreLikeThisCardOpensItsLink() {
        let app = launchDemo()
        XCTAssertTrue(element(app, "today-link-4").waitForExistence(timeout: Self.launchTimeout))

        // Today's stack has no destination of its own: the screen brings it.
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
        app.tabBars.buttons["Inbox"].tap()
        let first = element(app, "link-link-1")
        XCTAssertTrue(first.waitForExistence(timeout: Self.stepTimeout))
        first.tap()
        openRelatedCard(app, "related-link-20")
        XCTAssertTrue(app.staticTexts["Tools that last"].waitForExistence(
            timeout: Self.stepTimeout
        ))
        // From a page opened by a card, its own cards open pages too.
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
        // Pull to refresh winds the well; the picks come back.
        lead.swipeDown(velocity: .slow)
        XCTAssertTrue(lead.waitForExistence(timeout: Self.stepTimeout))

        // A pick opens its link's screen, zooming out of the cover, and Back returns to Today.
        lead.tap()
        XCTAssertTrue(element(app, "detail-more").waitForExistence(timeout: Self.stepTimeout))
        keepScreenshot(app, "today-detail")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(lead.waitForExistence(timeout: Self.stepTimeout))

        let picks = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'today-link-'"))
        // Each Done sinks its pick into the well and fills the day's progress line.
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
        // The well turns like a dial under a drag.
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
        // Off until the person turns it on: no permission prompt on the way here.
        XCTAssertFalse(element(app, "reminder-time").exists)
        keepScreenshot(app, "account-reminder")
        keepScreenshot(app, "account-top")
        element(app, "account-done").tap()
        XCTAssertTrue(element(app, "today-link-4").waitForExistence(timeout: Self.stepTimeout))
    }

    func testThePlusSheetSavesALinkIntoTheInbox() {
        let app = launchDemo()
        app.tabBars.buttons["Inbox"].tap()
        let plus = app.tabBars.buttons["Add"]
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
        XCTAssertTrue(app.staticTexts["https://example.com/mcp"].exists)
        XCTAssertTrue(app.buttons["Copy"].exists)
        app.buttons["Copy"].tap()
        XCTAssertTrue(app.buttons["Copied"].waitForExistence(timeout: Self.stepTimeout))
        keepScreenshot(app, "account-use-with-claude")
    }

    func testDoneTakesALinkOutOfTheInbox() {
        let app = launchDemo()
        app.tabBars.buttons["Inbox"].tap()
        let firstLink = element(app, "link-link-1")
        XCTAssertTrue(firstLink.waitForExistence(timeout: Self.launchTimeout))
        swipeDone(app, firstLink)

        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: firstLink)
        waitForExpectations(timeout: Self.stepTimeout)
    }

    func testDeleteOffersUndoThatBringsTheLinkBack() {
        let app = launchDemo(["-long-undo"])
        app.tabBars.buttons["Inbox"].tap()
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
        app.tabBars.buttons["Inbox"].tap()
        XCTAssertTrue(element(app, "link-link-1").waitForExistence(timeout: Self.launchTimeout))

        element(app, "feed-menu").tap()
        // The submenu reads its choice too ("Space, All spaces").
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
        app.tabBars.buttons["Inbox"].tap()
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

    /// A swipe may run Done itself (a full swipe) or only reveal the button; tap it then.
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

    /// A row by its accessibility identifier, whatever element type the list exposes it as.
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// A More like this card, scrolled into view from the foot of the page.
    private func openRelatedCard(_ app: XCUIApplication, _ identifier: String) {
        let header = app.staticTexts["More like this"]
        XCTAssertTrue(header.waitForExistence(timeout: Self.stepTimeout), "no More like this")
        app.swipeUp()
        // The card is an "other" element carrying its identifier, not a button, in this tree.
        let card = element(app, identifier)
        XCTAssertTrue(card.waitForExistence(timeout: Self.stepTimeout), "\(identifier) is missing")
        // Its cover, which stays clear of the Open bar at the foot of the page.
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
    }

    private func keepScreenshot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
