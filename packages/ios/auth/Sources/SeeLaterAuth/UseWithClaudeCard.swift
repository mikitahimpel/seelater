import SeeLaterPlatform
import SeeLaterUI
import SwiftUI

public struct UseWithClaudeCard: View {
    public static let claudeConnectorsURL = URL(string: "https://claude.ai/customize/connectors")!
    static let copiedFor: Duration = .seconds(2)

    static let steps = [
        "Copy the address above.",
        "In Claude, open Customize → Connectors, tap Add, then Add custom connector, and paste it.",
        "Tap Connect, sign in to SeeLater and allow Claude.",
    ]

    static let questions = [
        "What did I save about sourdough?",
        "Summarise my Inbox.",
        "What's open on my Mac?",
    ]

    private static var labelSpacing: CGFloat { 6 }
    /// The field hugs Copy by this much on every side, so the two capsules are concentric.
    private static var fieldInset: CGFloat { 6 }

    let connectorURL: URL
    let isEmbedded: Bool
    let copy: @MainActor (URL) -> Void

    @Environment(\.openURL) private var openURL
    @State private var copiedCount = 0
    @State private var showsCopied = false

    public init(
        connectorURL: URL,
        isEmbedded: Bool = false,
        copy: @escaping @MainActor (URL) -> Void = Clipboard.copy
    ) {
        self.connectorURL = connectorURL
        self.isEmbedded = isEmbedded
        self.copy = copy
    }

    /// The address without its scheme, so it reads on one line; Copy still copies the whole URL.
    static func shownAddress(_ url: URL) -> String {
        let full = url.absoluteString
        guard let scheme = url.scheme else {
            return full
        }
        let prefix = scheme + "://"
        guard full.hasPrefix(prefix) else {
            return full
        }
        return String(full.dropFirst(prefix.count))
    }

    public var body: some View {
        content
            .sensoryFeedback(.success, trigger: copiedCount)
            .accessibilityIdentifier("use-with-claude-card")
    }

    @ViewBuilder private var content: some View {
        if isEmbedded {
            VStack(alignment: .leading, spacing: 16) {
                address
                stepList
                openClaude
                questionList
            }
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 20) {
                header
                address
                stepList
                openClaude
                questionList
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.fill.quaternary, in: .rect(cornerRadius: 28, style: .continuous))
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            AppMark(size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("Use with Claude")
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("Ask Claude about the links you saved.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// One capsule with Copy at its end; at large text sizes Copy moves under the address.
    private var address: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                addressText
                    .fixedSize()
                Spacer(minLength: 0)
                copyButton
            }
            .padding(.leading, 16)
            .padding([.trailing, .vertical], Self.fieldInset)
            .background(addressFill, in: .capsule)

            VStack(alignment: .leading, spacing: 10) {
                addressText
                    .minimumScaleFactor(0.7)
                copyButton
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(addressFill, in: .rect(cornerRadius: 22, style: .continuous))
        }
    }

    private var addressFill: AnyShapeStyle {
        isEmbedded ? AnyShapeStyle(.fill.quaternary) : AnyShapeStyle(.background)
    }

    private var addressText: some View {
        Text(Self.shownAddress(connectorURL))
            .font(.footnote.monospaced())
            .lineLimit(1)
            .textSelection(.enabled)
            .accessibilityLabel(connectorURL.absoluteString)
            .accessibilityIdentifier("claude-connector-url")
    }

    private var copyButton: some View {
        Button {
            copyAddress()
        } label: {
            HStack(spacing: Self.labelSpacing) {
                Image(systemName: showsCopied ? "checkmark" : "doc.on.doc")
                    .imageScale(.small)
                    .contentTransition(.symbolEffect(.replace))
                copyTitle
            }
            .fontWeight(.semibold)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .accessibilityLabel(showsCopied ? "Copied" : "Copy")
        .accessibilityIdentifier("claude-copy")
    }

    /// Keeps the width of the longer title, so the capsule doesn't jump when Copy turns to Copied.
    private var copyTitle: some View {
        ZStack {
            Text("Copied")
                .hidden()
            Text(showsCopied ? "Copied" : "Copy")
        }
    }

    private var stepList: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(Self.steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("\(index + 1)")
                        .font(.footnote.weight(.bold).monospacedDigit())
                        .frame(width: 24, height: 24)
                        .background(.fill.tertiary, in: .circle)
                        .accessibilityHidden(true)
                    Text(step)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Step \(index + 1). \(step)")
            }
            Text("Added on the web, the connector shows up in the Claude app too.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var openClaude: some View {
        Button {
            openURL(Self.claudeConnectorsURL)
        } label: {
            HStack(spacing: Self.labelSpacing) {
                Image(systemName: "arrow.up.forward.app")
                Text("Open Claude")
            }
            .font(.body.weight(.semibold))
            // The sheet tints with .primary, which the prominent fill takes; the title inverts it.
            .foregroundStyle(.background)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .accessibilityIdentifier("claude-open")
    }

    private var questionList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Then ask")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            ForEach(Self.questions, id: \.self) { question in
                Text("“\(question)”")
                    .font(.subheadline)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func copyAddress() {
        copy(connectorURL)
        copiedCount += 1
        withAnimation(.snappy) {
            showsCopied = true
        }
        let current = copiedCount
        Task {
            try? await Task.sleep(for: Self.copiedFor)
            if current == copiedCount {
                withAnimation(.snappy) {
                    showsCopied = false
                }
            }
        }
    }
}

#Preview("Use with Claude") {
    ScrollView {
        UseWithClaudeCard(connectorURL: URL(string: "https://seelater.example.com/mcp")!)
            .padding()
    }
}
