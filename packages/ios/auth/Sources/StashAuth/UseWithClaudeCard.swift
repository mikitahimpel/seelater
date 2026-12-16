import StashPlatform
import StashUI
import SwiftUI

/// Account's "Use with Claude" card: the connector's address to copy, the three steps that
/// really work today (the connector is added in Claude on the web and then follows the account
/// to the Claude app), a button to the right Claude page and what to ask afterwards.
public struct UseWithClaudeCard: View {
    /// Where Claude's connectors are managed. There is no deep link into the iPhone app.
    public static let claudeConnectorsURL = URL(string: "https://claude.ai/customize/connectors")!
    /// How long the Copy button says "Copied".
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

    let connectorURL: URL
    /// Inside a settings row: without its own header, padding and card.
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

    private var address: some View {
        HStack(spacing: 12) {
            Text(connectorURL.absoluteString)
                .font(.callout.monospaced())
                .textSelection(.enabled)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("claude-connector-url")
            Button {
                copyAddress()
            } label: {
                Label(
                    showsCopied ? "Copied" : "Copy",
                    systemImage: showsCopied ? "checkmark" : "doc.on.doc"
                )
                .font(.subheadline.weight(.semibold))
                .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.glass)
            .accessibilityIdentifier("claude-copy")
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(
            isEmbedded ? AnyShapeStyle(.fill.quaternary) : AnyShapeStyle(.background),
            in: .rect(cornerRadius: 18, style: .continuous)
        )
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
            Label("Open Claude", systemImage: "arrow.up.forward.app")
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 36)
        }
        .buttonStyle(.glass)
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
        UseWithClaudeCard(connectorURL: URL(string: "https://stash.example.com/mcp")!)
            .padding()
    }
}
