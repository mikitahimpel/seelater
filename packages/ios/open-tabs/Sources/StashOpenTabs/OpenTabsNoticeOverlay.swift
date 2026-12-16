import SwiftUI

struct OpenTabsNoticeOverlay: ViewModifier {
    let model: OpenTabsModel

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
            }
    }

    private var transition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity)
    }

    private var animation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0)
    }

    private func capsule(_ notice: OpenTabsNotice) -> some View {
        HStack(spacing: 12) {
            Label(notice.message, systemImage: notice.systemImage)
                .font(.subheadline.weight(.medium))
                .lineLimit(2)
            if notice.offersUndo {
                Button("Undo") {
                    model.undoBulk()
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .accessibilityIdentifier("undo-bulk")
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, notice.offersUndo ? 6 : 18)
        .padding(.vertical, notice.offersUndo ? 6 : 12)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("open-tabs-notice")
    }
}

extension View {
    func openTabsNotice(_ model: OpenTabsModel) -> some View {
        modifier(OpenTabsNoticeOverlay(model: model))
    }
}
