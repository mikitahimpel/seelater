import SwiftUI

/// The app's one type system. Reading text (link titles, AI summaries) is New York, the system
/// serif, so the app reads like a calm magazine; everything that works the app (buttons, tabs,
/// meta, nav titles) stays SF. A few sizes with clear steps between them, each scaling with
/// Dynamic Type from its text style. Use `.stashText(_:)` and nothing else for these roles.
public enum StashTextStyle: CaseIterable, Sendable {
    /// A link's screen: the title over the summary.
    case detailTitle
    /// A hero card's title (Today).
    case heroTitle
    /// A row's title in the Inbox, search and Open now.
    case rowTitle
    /// A small card's title (More like this).
    case cardTitle
    /// A row's or a card's summary.
    case summary
    /// The summary on a link's screen: the text the person came to read.
    case reading
    /// Site, time, counts: `example.com · 2 hours ago`.
    case meta
    /// A section's heading inside a screen ("More like this"): calmer than the titles under it.
    case section

    var spec: Spec {
        switch self {
        case .detailTitle:
            Spec(size: 30, relativeTo: .title, weight: .semibold, serif: true, tracking: -0.6)
        case .heroTitle:
            Spec(size: 24, relativeTo: .title2, weight: .semibold, serif: true, tracking: -0.4)
        case .rowTitle:
            Spec(size: 18, relativeTo: .body, weight: .medium, serif: true, tracking: -0.15)
        case .cardTitle:
            Spec(size: 15, relativeTo: .subheadline, weight: .medium, serif: true, tracking: -0.1)
        case .summary:
            Spec(size: 16, relativeTo: .callout, weight: .regular, serif: true, leading: 1.35)
        case .reading:
            Spec(size: 18, relativeTo: .body, weight: .regular, serif: true, leading: 1.4)
        case .meta:
            Spec(size: 13, relativeTo: .footnote, weight: .regular, serif: false)
        case .section:
            Spec(size: 17, relativeTo: .headline, weight: .semibold, serif: false)
        }
    }

    /// One style's numbers.
    struct Spec {
        let size: CGFloat
        let relativeTo: Font.TextStyle
        let weight: Font.Weight
        let serif: Bool
        /// Points; negative pulls big titles together.
        var tracking: CGFloat = 0
        /// Line height as a multiple of the size. The font's own leading is about 1.2×; titles
        /// keep it, body text gets more air.
        var leading: CGFloat = 1.2
    }
}

/// The colour a style is set in, on top of the font.
public enum StashTextTone: Sendable {
    /// Titles and reading text.
    case primary
    /// Summaries in rows: the text, quieter.
    case quiet
    /// Meta lines and section notes.
    case secondary
}

struct StashTextModifier: ViewModifier {
    /// The font's own line height, as a share of its size, that `leading` adds to.
    private static let naturalLeading: CGFloat = 1.2

    let style: StashTextStyle
    let tone: StashTextTone

    @ScaledMetric private var size: CGFloat

    init(style: StashTextStyle, tone: StashTextTone) {
        self.style = style
        self.tone = tone
        let spec = style.spec
        _size = ScaledMetric(wrappedValue: spec.size, relativeTo: spec.relativeTo)
    }

    func body(content: Content) -> some View {
        let spec = style.spec
        content
            .font(font(spec))
            .tracking(spec.tracking)
            .lineSpacing(max(0, (spec.leading - Self.naturalLeading) * size))
            .foregroundStyle(foreground)
    }

    private func font(_ spec: StashTextStyle.Spec) -> Font {
        let design: Font.Design = spec.serif ? .serif : .default
        let base = Font.system(size: size, weight: spec.weight, design: design)
        return style == .meta ? base.monospacedDigit() : base
    }

    private var foreground: AnyShapeStyle {
        switch tone {
        case .primary:
            AnyShapeStyle(.primary)
        case .quiet:
            AnyShapeStyle(.primary.opacity(0.6))
        case .secondary:
            AnyShapeStyle(.secondary)
        }
    }
}

public extension View {
    /// Sets text in one of the app's styles.
    func stashText(_ style: StashTextStyle, tone: StashTextTone = .primary) -> some View {
        modifier(StashTextModifier(style: style, tone: tone))
    }

    /// Caps a reading column at about 34 em of its text, so lines never run the full width of a
    /// large phone or an iPad.
    func readingMeasure(alignment: Alignment = .leading) -> some View {
        frame(maxWidth: StashTypography.readingWidth, alignment: alignment)
    }
}

/// Text helpers that go with the styles.
public enum StashTypography {
    /// About 34 em of 18 pt reading text.
    public static let readingWidth: CGFloat = 612

    /// The separator of a meta line: a middle dot between thin spaces.
    public static let separator = "\u{2009}·\u{2009}"

    /// Joins meta parts (`example.com`, `2 hours ago`) with the separator.
    public static func meta(_ parts: [String]) -> String {
        parts.filter { !$0.isEmpty }.joined(separator: separator)
    }

    /// Binds the last two words of a title with a no-break space, so a title never ends on a
    /// lonely word on its own line.
    public static func title(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let lastSpace = trimmed.lastIndex(of: " ") else {
            return trimmed
        }
        let lastWord = trimmed[trimmed.index(after: lastSpace)...]
        // A long last word would push a whole line down; only short ones are bound.
        guard lastWord.count <= 12 else {
            return trimmed
        }
        return trimmed.replacingCharacters(in: lastSpace...lastSpace, with: "\u{00A0}")
    }
}

/// Text cut to whole words: at most `lines` lines in `style`, ending in "…" after the last word
/// that fits, never mid-word ("the ones that r…").
public struct WholeWordsText: View {
    /// The most words dropped one at a time before giving up and letting the text truncate.
    private static let maxCandidates = 40

    let text: String
    let lines: Int
    let style: StashTextStyle
    let tone: StashTextTone

    public init(
        _ text: String,
        lines: Int,
        style: StashTextStyle,
        tone: StashTextTone = .primary
    ) {
        self.text = text
        self.lines = lines
        self.style = style
        self.tone = tone
    }

    public var body: some View {
        WholeWordsLayout {
            // The ruler: exactly `lines` lines in this style, never shown.
            Text(Array(repeating: "Hg", count: lines).joined(separator: "\n"))
                .stashText(style, tone: tone)
            ForEach(Self.candidates(for: text), id: \.self) { candidate in
                Text(candidate)
                    .stashText(style, tone: tone)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }

    /// The text, then the text shortened a word at a time with "…".
    static func candidates(for text: String) -> [String] {
        let words = text.split(separator: " ")
        var result = [text]
        var count = words.count - 1
        while count > 0, result.count < maxCandidates {
            var shortened = words[0..<count].joined(separator: " ")
            // No dangling punctuation before the ellipsis.
            while let last = shortened.last, ",;:.-–—".contains(last) {
                shortened.removeLast()
            }
            result.append(shortened + "…")
            count -= 1
        }
        return result
    }
}

/// Shows the longest of its candidates (subviews after the first) that fits in the height of
/// the first, the ruler; the rest are measured but placed out of sight. Candidates run from
/// longest to shortest, so a binary search finds the one in a few measurements.
struct WholeWordsLayout: Layout {
    /// Where unchosen subviews go: far off the screen's leading edge.
    private static let away = CGPoint(x: -100_000, y: 0)

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let chosen = choose(width: proposal.width, subviews: subviews) else {
            return .zero
        }
        let measure = ProposedViewSize(width: proposal.width, height: nil)
        let size = subviews[chosen].sizeThatFits(measure)
        return CGSize(width: proposal.width ?? size.width, height: size.height)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let chosen = choose(width: bounds.width, subviews: subviews)
        for index in subviews.indices {
            if index == chosen {
                subviews[index].place(
                    at: bounds.origin,
                    proposal: ProposedViewSize(width: bounds.width, height: nil)
                )
            } else {
                subviews[index].place(at: Self.away, proposal: .zero)
            }
        }
    }

    /// The index of the longest candidate as tall as the ruler or less; the shortest when none.
    private func choose(width: CGFloat?, subviews: Subviews) -> Int? {
        guard subviews.count > 1 else {
            return nil
        }
        let measure = ProposedViewSize(width: width, height: nil)
        let limit = subviews[0].sizeThatFits(measure).height + 0.5
        var low = 1
        var high = subviews.count - 1
        var best = high
        while low <= high {
            let middle = (low + high) / 2
            if subviews[middle].sizeThatFits(measure).height <= limit {
                best = middle
                high = middle - 1
            } else {
                low = middle + 1
            }
        }
        return best
    }
}
