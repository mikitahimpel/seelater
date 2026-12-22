import SeeLaterUI
import SwiftUI

extension View {
    func openTabsNotice(_ model: OpenTabsModel) -> some View {
        noticeCapsule(
            model.notice.map { notice in
                NoticeCapsuleContent(
                    id: notice.id,
                    message: notice.message,
                    systemImage: notice.systemImage,
                    undoIdentifier: notice.offersUndo ? "undo-bulk" : nil,
                    undo: { model.undoBulk() }
                )
            },
            identifier: "open-tabs-notice"
        )
    }
}
