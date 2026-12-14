import Foundation
import Observation
import StashAPI
import StashDigest

/// Which tab shows, and a link the widget asked to open: the evening notification and the widget
/// reach the screens through it.
@MainActor
@Observable
final class AppRouter {
    enum Screen: Hashable {
        case today
        case inbox
        case openNow
        case search
    }

    var screen = Screen.today
    /// Account shows as a sheet over the tabs, from the person button of Today and the Inbox.
    var isShowingAccount = false
    /// A widget's link, waiting for the signed-in screens to open it in the browser.
    private(set) var pendingLink: (id: LinkID, url: URL)?

    /// Follows a tap on the widget (`seelater://today…`); answers whether the URL was the app's.
    func handle(_ url: URL) -> Bool {
        guard let link = TodayLink(url: url) else {
            return false
        }
        showToday()
        if case .open(let id, let page) = link {
            pendingLink = (id, page)
        }
        return true
    }

    /// Today in front, with no sheet over it: where the reminder and the widget lead.
    func showToday() {
        isShowingAccount = false
        screen = .today
    }

    /// The pending link, once: the screen that opens it takes it.
    func takePendingLink() -> (id: LinkID, url: URL)? {
        let link = pendingLink
        pendingLink = nil
        return link
    }
}
