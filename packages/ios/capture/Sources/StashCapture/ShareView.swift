import StashUI
import SwiftUI

/// What the share sheet shows while it saves and after.
public enum SharePhase: Equatable, Sendable {
    case saving
    case saved(CaptureReceipt)
    case failed(String)
}

/// The share extension's sheet: the mark, one status, and Done. A save lights the mark's core
/// and ticks, then the sheet closes itself.
public struct ShareView: View {
    /// The mark's side: large enough to read as the brand, small enough to leave room for text.
    private static let markSize: CGFloat = 72
    /// The core's light takes this long to fill the sheet.
    private static let bloomDuration: TimeInterval = 0.9

    let phase: SharePhase
    let done: () -> Void

    @State private var markCenter: CGPoint?
    @State private var bloomStart: Date?

    public init(phase: SharePhase, done: @escaping () -> Void) {
        self.phase = phase
        self.done = done
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Spacer()
                AppMark(size: Self.markSize)
                    .onGeometryChange(for: CGPoint.self) { proxy in
                        let frame = proxy.frame(in: .global)
                        return CGPoint(x: frame.midX, y: frame.midY)
                    } action: { markCenter = $0 }
                content
                Spacer()
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity)
            .background {
                CoreBloom(
                    center: markCenter,
                    startedAt: bloomStart,
                    delay: 0,
                    duration: Self.bloomDuration
                )
                .opacity(0.35)
                .ignoresSafeArea()
            }
            .navigationTitle("SeeLater")
            .navigationBarTitleDisplayModeInline()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: done)
                        .accessibilityIdentifier("share-done")
                }
            }
        }
        .tint(.primary)
        .onChange(of: phase, initial: true) { _, phase in
            if case .saved = phase {
                bloomStart = Date()
            }
        }
        .sensoryFeedback(.success, trigger: phase) { _, phase in
            if case .saved = phase {
                return true
            }
            return false
        }
        .sensoryFeedback(.error, trigger: phase) { _, phase in
            if case .failed = phase {
                return true
            }
            return false
        }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .saving:
            ProgressView("Saving…")
        case .saved(.uploading):
            message(
                title: "Saved to SeeLater",
                detail: "It uploads in the background, also if you're offline now.",
                systemImage: "checkmark.circle"
            )
        case .saved(.waitingForSignIn):
            message(
                title: "Kept for later",
                detail: "Open SeeLater and sign in. The link uploads then.",
                systemImage: "person.crop.circle.badge.exclamationmark"
            )
        case .failed(let message):
            self.message(title: "Not saved", detail: message, systemImage: "exclamationmark.circle")
        }
    }

    private func message(title: String, detail: String, systemImage: String) -> some View {
        VStack(spacing: 6) {
            Label(title, systemImage: systemImage)
                .font(.title3.bold())
                .contentTransition(.symbolEffect(.replace))
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("share-status")
    }
}

extension View {
    /// The inline title on iOS; macOS (where the package's tests build) has no such mode.
    @ViewBuilder
    func navigationBarTitleDisplayModeInline() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}
