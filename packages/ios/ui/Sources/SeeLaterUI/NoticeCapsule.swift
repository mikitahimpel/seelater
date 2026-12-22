import SwiftUI

public struct NoticeCapsuleContent {
    public let id: Int
    public let message: String
    public let systemImage: String
    public let undoIdentifier: String?
    public let undo: () -> Void

    public init(
        id: Int,
        message: String,
        systemImage: String,
        undoIdentifier: String? = nil,
        undo: @escaping () -> Void = {}
    ) {
        self.id = id
        self.message = message
        self.systemImage = systemImage
        self.undoIdentifier = undoIdentifier
        self.undo = undo
    }

    var offersUndo: Bool { undoIdentifier != nil }
}

struct NoticeCapsuleOverlay: ViewModifier {
    let notice: NoticeCapsuleContent?
    let identifier: String
    let clearance: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.tabBarClearance) private var tabBarClearance

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            ZStack {
                if let notice {
                    capsule(notice)
                        .id(notice.id)
                        .transition(transition)
                }
            }
            .animation(animation, value: notice?.id)
            .padding(.bottom, clearance + tabBarClearance)
        }
    }

    private var transition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity)
    }

    private var animation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0)
    }

    private func capsule(_ notice: NoticeCapsuleContent) -> some View {
        HStack(spacing: 12) {
            Label(notice.message, systemImage: notice.systemImage)
                .font(.subheadline.weight(.medium))
                .lineLimit(2)
            if let undoIdentifier = notice.undoIdentifier {
                Button("Undo", action: notice.undo)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .accessibilityIdentifier(undoIdentifier)
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, notice.offersUndo ? 6 : 18)
        .padding(.vertical, notice.offersUndo ? 6 : 12)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }
}

@MainActor
private final class UndoTarget {
    var undo: () -> Void = {}
}

struct ShakeToUndo: ViewModifier {
    let notice: NoticeCapsuleContent?

    @Environment(\.undoManager) private var undoManager
    @State private var target = UndoTarget()

    func body(content: Content) -> some View {
        content.onChange(of: notice?.id, initial: true) {
            undoManager?.removeAllActions(withTarget: target)
            guard let notice, notice.offersUndo else {
                return
            }
            target.undo = notice.undo
            undoManager?.registerUndo(withTarget: target) { target in
                MainActor.assumeIsolated { target.undo() }
            }
            undoManager?.setActionName(notice.message)
        }
    }
}

extension View {
    public func noticeCapsule(
        _ notice: NoticeCapsuleContent?,
        identifier: String,
        clearance: CGFloat = 0
    ) -> some View {
        modifier(NoticeCapsuleOverlay(notice: notice, identifier: identifier, clearance: clearance))
            .modifier(ShakeToUndo(notice: notice))
    }
}
