import StashAPI
import SwiftUI

/// Opening a link grows its screen out of the cover that was tapped: a row's thumbnail or a
/// More like this card is the zoom's source, the link's screen its destination. The list
/// that owns the navigation puts its namespace in the environment (`coverZoom`).
extension EnvironmentValues {
    @Entry var coverZoom: Namespace.ID?
}

extension View {
    /// Marks this cover as where `id`'s screen zooms out of, when a namespace is set.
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

    /// The link's screen zooms out of its source cover.
    @ViewBuilder func zoomDestination(id: LinkID, in namespace: Namespace.ID) -> some View {
        #if os(iOS)
        navigationTransition(.zoom(sourceID: id, in: namespace))
        #else
        self
        #endif
    }

    /// A list of links whose rows open with the zoom: sets the namespace for the rows and the
    /// destination for the link's screen.
    func linkDestinations(model: LinksModel, zoom namespace: Namespace.ID) -> some View {
        environment(\.coverZoom, namespace)
            .navigationDestination(for: LinkRoute.self) { route in
                LinkDetailView(id: route.id, model: model)
                    .zoomDestination(id: route.id, in: namespace)
                    .environment(\.coverZoom, namespace)
            }
    }
}

/// The destinations of links screens for a stack this package does not own (Today's): what a
/// link's screen links to, More like this, opens with the zoom from there too.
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
