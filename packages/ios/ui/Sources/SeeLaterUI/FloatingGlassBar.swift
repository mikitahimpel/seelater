import SwiftUI

public struct FloatingGlassBar<Content: View>: View {
    private static var mergeSpacing: CGFloat { 12 }

    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        GlassEffectContainer(spacing: Self.mergeSpacing) {
            HStack(spacing: Self.mergeSpacing) {
                content
            }
            .controlSize(.large)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}
