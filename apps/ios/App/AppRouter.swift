import Foundation
import Observation
import SeeLaterAPI
import SeeLaterAuth
import SeeLaterDigest

@MainActor
@Observable
final class AppRouter {
    enum Screen: Hashable {
        case today
        case inbox
        case openNow
        case add
    }

    var screen = Screen.today
    var isShowingAccount = false
    var accountFocus: AccountSection?
    var isShowingAddLink = false
    private(set) var pendingLink: (id: LinkID, url: URL)?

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

    func showClaudeCard() {
        accountFocus = .claude
        isShowingAccount = true
    }

    func showToday() {
        isShowingAccount = false
        isShowingAddLink = false
        screen = .today
    }

    func takePendingLink() -> (id: LinkID, url: URL)? {
        let link = pendingLink
        pendingLink = nil
        return link
    }
}
