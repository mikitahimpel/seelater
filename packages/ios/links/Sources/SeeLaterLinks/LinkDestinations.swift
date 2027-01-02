import SwiftUI

extension View {
    func linkDestinations(model: LinksModel) -> some View {
        navigationDestination(for: LinkRoute.self) { route in
            LinkDetailView(id: route.id, model: model)
        }
    }
}

public struct LinkStackDestinations: ViewModifier {
    let model: LinksModel

    public init(model: LinksModel) {
        self.model = model
    }

    public func body(content: Content) -> some View {
        content.linkDestinations(model: model)
    }
}
