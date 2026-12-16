import SeeLaterAPI
import SwiftUI

extension EnvironmentValues {
    @Entry var coverZoom: Namespace.ID?
}

extension View {
    @ViewBuilder func zoomSource(id: LinkID, in namespace: Namespace.ID?) -> some View {
        #if os(iOS)
        if let namespace {
            matchedTransitionSource(id: id, in: namespace) { source in
                source.clipShape(.rect(cornerRadius: 12, style: .continuous))
            }
        } else {
            self
        }
        #else
        self
        #endif
    }

    @ViewBuilder func zoomDestination(id: LinkID, in namespace: Namespace.ID) -> some View {
        #if os(iOS)
        navigationTransition(.zoom(sourceID: id, in: namespace))
        #else
        self
        #endif
    }

    func linkDestinations(model: LinksModel, zoom namespace: Namespace.ID) -> some View {
        environment(\.coverZoom, namespace)
            .navigationDestination(for: LinkRoute.self) { route in
                LinkDetailView(id: route.id, model: model)
                    .zoomDestination(id: route.id, in: namespace)
                    .environment(\.coverZoom, namespace)
            }
    }
}

public struct LinkStackDestinations: ViewModifier {
    let model: LinksModel
    @Namespace private var covers

    public init(model: LinksModel) {
        self.model = model
    }

    public func body(content: Content) -> some View {
        content.linkDestinations(model: model, zoom: covers)
    }
}
