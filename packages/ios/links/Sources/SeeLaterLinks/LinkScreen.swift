import SeeLaterAPI
import SwiftUI

public struct LinkScreen: View {
    let link: SeeLaterAPI.Link
    let model: LinksModel

    public init(link: SeeLaterAPI.Link, model: LinksModel) {
        self.link = link
        self.model = model
    }

    public var body: some View {
        LinkDetailView(id: link.id, model: model, fallback: link)
            .linkBrowser()
    }
}
