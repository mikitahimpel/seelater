import SeeLaterPlatform

/// Remembers whether the pasteboard holds a link, so the Add sheet knows before it opens.
/// The answer holds until the pasteboard's change count moves.
@MainActor
public final class CopiedLinkCache {
    private struct Answer {
        let changeCount: Int
        let hasLink: Bool
    }

    private let pasteboard: any PasteboardLinkDetecting
    private var answer: Answer?

    public init(pasteboard: any PasteboardLinkDetecting) {
        self.pasteboard = pasteboard
    }

    public var knownAnswer: Bool? {
        guard let answer, answer.changeCount == pasteboard.changeCount() else {
            return nil
        }
        return answer.hasLink
    }

    @discardableResult
    public func refresh() async -> Bool {
        if let knownAnswer {
            return knownAnswer
        }
        let changeCount = pasteboard.changeCount()
        let hasLink = await pasteboard.hasLink()
        answer = Answer(changeCount: changeCount, hasLink: hasLink)
        return hasLink
    }
}
