public struct LinkNotice: Sendable, Equatable, Identifiable {
    public enum Undo: Sendable, Equatable {
        case delete
        case done
    }

    public var id = 0
    public let message: String
    public let systemImage: String
    public let undo: Undo?

    public var offersUndo: Bool { undo != nil }

    public init(message: String, systemImage: String, undo: Undo? = nil) {
        self.message = message
        self.systemImage = systemImage
        self.undo = undo
    }
}

public struct LinkFeedback: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        case success
        case warning
        case selection
        case failure
    }

    public let id: Int
    public let kind: Kind
}
