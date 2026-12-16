import Foundation
import Observation
import SeeLaterUI
import SwiftUI

@MainActor
@Observable
public final class ClaudeOnboarding {
    static let seenKey = "claude-onboarding.seen"

    public private(set) var isOffered: Bool
    @ObservationIgnored private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.isOffered = !defaults.bool(forKey: Self.seenKey)
    }

    public func finish() {
        defaults.set(true, forKey: Self.seenKey)
        isOffered = false
    }
}

public struct ClaudeOnboardingCard: View {
    let show: () -> Void
    let dismiss: () -> Void

    @State private var taps = 0

    public init(show: @escaping () -> Void, dismiss: @escaping () -> Void) {
        self.show = show
        self.dismiss = dismiss
    }

    public var body: some View {
        HStack(spacing: 12) {
            AppMark(size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text("Ask Claude about your links")
                    .font(.subheadline.weight(.semibold))
                Text("Connect SeeLater to Claude in a minute.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button("Show me") {
                taps += 1
                show()
            }
            .buttonStyle(.glass)
            .accessibilityIdentifier("claude-onboarding-show")
            Button {
                taps += 1
                dismiss()
            } label: {
                Label("Dismiss", systemImage: "xmark")
                    .labelStyle(.iconOnly)
                    .font(.footnote.weight(.semibold))
                    .frame(width: 32, height: 32)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("claude-onboarding-dismiss")
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
        .tint(.primary)
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("claude-onboarding-card")
    }
}
