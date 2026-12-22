import SeeLaterUI
import SwiftUI

struct TabsPlaceholder: View {
    private static let rowCount = 4
    private static let iconSide: CGFloat = 28
    private static let iconCorner: CGFloat = 0.22

    var body: some View {
        Section {
            ForEach(0..<Self.rowCount, id: \.self) { index in
                row(index)
            }
        } header: {
            HStack(spacing: 10) {
                Text("Device name")
                    .font(.headline)
                Text("12")
                    .font(.subheadline.monospacedDigit())
                Spacer(minLength: 0)
            }
            .textCase(nil)
            .loadingPlaceholder()
        }
        .headerProminence(.increased)
    }

    private func row(_ index: Int) -> some View {
        HStack(spacing: 12) {
            LinkCover(seed: "placeholder-\(index)")
                .frame(width: Self.iconSide, height: Self.iconSide)
                .clipShape(
                    .rect(cornerRadius: Self.iconSide * Self.iconCorner, style: .continuous)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text("A page title that fills the line")
                    .seeLaterText(.body)
                    .lineLimit(1)
                Text("example.com")
                    .seeLaterText(.meta, tone: .secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .loadingPlaceholder()
    }
}
