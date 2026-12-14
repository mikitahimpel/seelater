import SwiftUI

/// The model's notice as a glass capsule at the bottom of the screen, with Undo after Delete.
/// It slides up from the edge and goes the same way. It floats over the content, so nothing under
/// it moves; `clearance` keeps it above controls that float at the bottom too.
struct LinkNoticeOverlay: ViewModifier {
    let model: LinksModel
    let clearance: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                ZStack {
                    if let notice = model.notice {
                        capsule(notice)
                            .id(notice.id)
                            .transition(transition)
                    }
                }
                .animation(animation, value: model.notice?.id)
                .padding(.bottom, clearance)
            }
    }

    private var transition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity)
    }

    /// Quick and without bounce: a notice reports, it doesn't celebrate.
    private var animation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0)
    }

    private func capsule(_ notice: LinkNotice) -> some View {
        HStack(spacing: 12) {
            Label(notice.message, systemImage: notice.systemImage)
                .font(.subheadline.weight(.medium))
                .lineLimit(2)
            if notice.offersUndo {
                Button("Undo") {
                    model.undoDelete()
                }
                // Not `.glassProminent`: tinted `.primary` it draws white on white in dark mode.
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .accessibilityIdentifier("undo-delete")
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, notice.offersUndo ? 6 : 18)
        .padding(.vertical, notice.offersUndo ? 6 : 12)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("link-notice")
    }
}

extension View {
    /// Shows the model's notices over this screen.
    func linkNotices(_ model: LinksModel, clearance: CGFloat = 0) -> some View {
        modifier(LinkNoticeOverlay(model: model, clearance: clearance))
    }

    /// A haptic for each action on a link: a tap for Done and a sent link, a heavier one for
    /// Delete, a light one for Undo, an error for a failure. Apply it once, over every screen
    /// that shares the model (a tab view keeps hidden tabs alive, so twice would play twice).
    public func linkHaptics(_ model: LinksModel) -> some View {
        sensoryFeedback(trigger: model.feedback) { _, feedback in
            switch feedback?.kind {
            case .success:
                .success
            case .warning:
                .impact(weight: .medium)
            case .selection:
                .selection
            case .failure:
                .error
            case nil:
                nil
            }
        }
    }
}
