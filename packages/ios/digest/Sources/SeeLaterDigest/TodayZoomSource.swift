import SeeLaterAPI
import SwiftUI

extension View {
    @ViewBuilder func zoomSource(_ id: LinkID, in namespace: Namespace.ID?) -> some View {
        if let namespace {
            matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }
}
