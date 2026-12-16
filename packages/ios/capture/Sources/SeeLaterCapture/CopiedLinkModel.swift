import Foundation
import Observation
import SeeLaterPlatform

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

    public func check() async {
        let count = pasteboard.changeCount()
        guard count != handledCount else {
            isOffered = false
            return
        }
        let holdsLink = await pasteboard.hasLink()
        guard pasteboard.changeCount() == count else {
            return
        }
        offeredCount = count
        isOffered = holdsLink
    }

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
