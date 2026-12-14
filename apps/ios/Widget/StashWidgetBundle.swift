import StashDigest
import SwiftUI
import WidgetKit

/// The widget extension: "Next to read" (in `packages/ios/digest`), drawn from the Today snapshot
/// the app writes into the App Group. It never talks to the api and never reads the token.
@main
struct StashWidgetBundle: WidgetBundle {
    var body: some Widget {
        NextToReadWidget()
    }
}
