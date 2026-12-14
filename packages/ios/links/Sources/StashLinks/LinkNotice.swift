/// A short message over the screen after an action: "Deleted" with Undo, "Opening on Work
/// laptop", or what failed.
public struct LinkNotice: Sendable, Equatable, Identifiable {
    /// A new number per notice, so the same message shown twice still counts as new.
    public var id = 0
    public let message: String
    public let systemImage: String
    /// Whether the notice offers Undo (only Delete's does).
    public let offersUndo: Bool

    public init(message: String, systemImage: String, offersUndo: Bool = false) {
        self.message = message
        self.systemImage = systemImage
        self.offersUndo = offersUndo
    }
}

/// The outcome of an action, for a haptic. Each action makes a new value (`id`), so two
/// successes in a row are felt twice.
public struct LinkFeedback: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// Done, Not done, sent, saved.
        case success
        /// Delete: something left.
        case warning
        /// Undo: a choice.
        case selection
        case failure
    }

    public let id: Int
    public let kind: Kind
}
