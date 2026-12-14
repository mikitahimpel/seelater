import StashUI
import SwiftUI

/// The end of the day's list: StashUI's `RingRipple`, a big well to play with (tap for a
/// ripple, drag to turn it like a dial), over what the day came to.
struct TodayCaughtUp: View {
    /// The well's side, in points: big enough to hold with a thumb.
    private static var wellSide: CGFloat { 200 }

    let finished: Int

    var body: some View {
        VStack(spacing: 20) {
            well
            VStack(spacing: 6) {
                Text("All caught up")
                    .font(.title2.weight(.bold))
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 32)
        .accessibilityIdentifier("today-caught-up")
    }

    private var detail: String {
        let links = finished == 1 ? "1 link" : "\(finished) links"
        return "\(links) read today. New picks come tomorrow."
    }

    private var well: some View {
        let shape = RoundedRectangle(cornerRadius: Self.wellSide * 0.26, style: .continuous)
        return RingRipple(seed: "all-caught-up")
            .frame(width: Self.wellSide, height: Self.wellSide)
            .clipShape(shape)
            .coverRim(shape)
    }
}

#Preview("All caught up") {
    TodayCaughtUp(finished: 3)
}
