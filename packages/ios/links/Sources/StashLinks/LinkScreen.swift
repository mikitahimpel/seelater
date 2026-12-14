import StashAPI
import SwiftUI

/// A link's screen for a link that is not in the Inbox's list, such as one of Today's picks: it
/// shows `link` at once and then the link as stored, as the Inbox's screen does.
public struct LinkScreen: View {
    let link: StashAPI.Link
    let model: LinksModel

    public init(link: StashAPI.Link, model: LinksModel) {
        self.link = link
        self.model = model
    }

    public var body: some View {
        LinkDetailView(id: link.id, model: model, fallback: link)
            .linkBrowser()
    }
}
