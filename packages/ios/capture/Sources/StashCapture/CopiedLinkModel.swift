import Foundation
import Observation
import StashPlatform

/// "Save the link you copied": whether the clipboard holds a link the person has not been
/// offered yet. It asks the clipboard what it holds without reading it, so iOS shows no alert,
/// and remembers the change count it answered, so one copy is offered once.
@MainActor
@Observable
public final class CopiedLinkModel {
    static let handledKey = "copied-link.handled-change-count"

    public enum Outcome: Equatable, Sendable {
        case saved
        case failed
        case dismissed
    }

    public private(set) var isOffered = false
    /// The latest save or dismissal, for a haptic.
    public private(set) var outcome: Outcome?

    @ObservationIgnored public let pasteboard: any PasteboardLinkDetecting
    @ObservationIgnored private let saver: any LinkSaving
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var offeredCount: Int?

    public init(
        pasteboard: any PasteboardLinkDetecting,
        saver: any LinkSaving,
        defaults: UserDefaults = .standard
    ) {
        self.pasteboard = pasteboard
        self.saver = saver
        self.defaults = defaults
    }

    /// Looks at the clipboard: the app came to the front.
    public func check() async {
        let count = pasteboard.changeCount()
        guard count != handledCount else {
            isOffered = false
            return
        }
        let holdsLink = await pasteboard.hasLink()
        // The clipboard may have changed while asking; the next check settles it.
        guard pasteboard.changeCount() == count else {
            return
        }
        offeredCount = count
        isOffered = holdsLink
    }

    /// The paste button gave the copied text: save its link. Answers whether one was found.
    @discardableResult
    public func save(pasted text: String) async -> Bool {
        guard let url = LinkText.firstWebURL(in: text) else {
            outcome = .failed
            return false
        }
        markHandled()
        do {
            _ = try await saver.save(url: url, title: nil)
            outcome = .saved
            return true
        } catch {
            outcome = .failed
            return false
        }
    }

    public func dismiss() {
        markHandled()
        outcome = .dismissed
    }

    private var handledCount: Int? {
        defaults.object(forKey: Self.handledKey) as? Int
    }

    private func markHandled() {
        isOffered = false
        if let offeredCount {
            defaults.set(offeredCount, forKey: Self.handledKey)
        }
    }
}
