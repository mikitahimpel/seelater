import SeeLaterAPI
import SwiftUI

enum ZoomSourceRadius {
    static let hero: CGFloat = 28
    static let thumbnail: CGFloat = 76 * 0.22
}

extension View {
    @ViewBuilder func zoomSource(
        _ id: LinkID, in namespace: Namespace.ID?, cornerRadius: CGFloat
    ) -> some View {
        if let namespace {
            matchedTransitionSource(id: id, in: namespace) { source in
                source.clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
            }
        } else {
            self
        }
    }
}
