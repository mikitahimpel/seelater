import SwiftUI

public struct AppMark: View {
    private static let cornerRatio: CGFloat = 0.2237

    let size: CGFloat

    public init(size: CGFloat) {
        self.size = size
    }

    public var body: some View {
        Image("AppMark", bundle: .module)
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: size * Self.cornerRatio, style: .continuous))
            .accessibilityHidden(true)
    }
}
