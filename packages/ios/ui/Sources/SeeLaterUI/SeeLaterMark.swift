import SwiftUI

public struct SeeLaterMark: View {
    let subtitle: String

    public init(subtitle: String) {
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(spacing: 8) {
            AppMark(size: 64)
            Text("SeeLater")
                .font(.largeTitle.bold())
            Text(subtitle)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }
}
