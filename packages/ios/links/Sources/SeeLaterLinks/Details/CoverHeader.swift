import SeeLaterAPI
import SeeLaterUI
import SwiftUI

struct CoverHeader: View {
    static let height: CGFloat = 200
    static let sideMargin: CGFloat = 16
    private static let turnPerPoint: Double = 0.12
    private static let openingWind: Double = -42

    let link: SeeLaterAPI.Link
    let scroll: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var unwind: Double = 0

    var body: some View {
        RemotePicture(
            url: LinkDisplay.imageURL(link), seed: LinkDisplay.host(link.url), frame: .hero,
            isVideo: LinkDisplay.isVideo(link)
        )
            .coverTurn(reduceMotion ? 0 : unwind + scroll * Self.turnPerPoint)
            .padding(.horizontal, Self.sideMargin)
            .onAppear(perform: openWell)
            .accessibilityHidden(true)
    }

    private func openWell() {
        guard !reduceMotion else {
            return
        }
        unwind = Self.openingWind
        withAnimation(.spring(duration: 0.7, bounce: 0)) {
            unwind = 0
        }
    }
}
