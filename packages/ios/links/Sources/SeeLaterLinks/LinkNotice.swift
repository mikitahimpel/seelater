public struct LinkNotice: Sendable, Equatable, Identifiable {
    public var id = 0
    public let message: String
    public let systemImage: String
    public let offersUndo: Bool

    public init(message: String, systemImage: String, offersUndo: Bool = false) {
        self.message = message
        self.systemImage = systemImage
        self.offersUndo = offersUndo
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
