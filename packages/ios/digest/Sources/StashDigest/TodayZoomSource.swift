import StashAPI
import SwiftUI

extension View {
    /// Marks this view as where a link's screen zooms out of, when Today opens links in-app.
    @ViewBuilder func zoomSource(_ id: LinkID, in namespace: Namespace.ID?) -> some View {
        if let namespace {
            matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }
}
