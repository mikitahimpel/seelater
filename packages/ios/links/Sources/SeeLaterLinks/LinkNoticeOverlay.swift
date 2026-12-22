import SeeLaterUI
import SwiftUI

extension View {
    func linkNotices(_ model: LinksModel, clearance: CGFloat = 0) -> some View {
        noticeCapsule(
            model.notice.map { notice in
                NoticeCapsuleContent(
                    id: notice.id,
                    message: notice.message,
                    systemImage: notice.systemImage,
                    undoIdentifier: undoIdentifier(notice.undo),
                    undo: { model.undo() }
                )
            },
            identifier: "link-notice",
            clearance: clearance
        )
    }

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

private func undoIdentifier(_ undo: LinkNotice.Undo?) -> String? {
    switch undo {
    case .delete:
        "undo-delete"
    case .done:
        "undo-done"
    case nil:
        nil
    }
}
