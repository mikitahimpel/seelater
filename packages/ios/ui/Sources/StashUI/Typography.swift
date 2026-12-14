import SwiftUI

/// The app's one type system, in SF, the system font: a few text styles with clear steps between
/// them, each a font with its tracking and leading, each scaling with Dynamic Type. Screens use
/// these named styles for text, not ad-hoc fonts.
///
/// Set text with `.stashText(_:tone:)` (face, leading and colour) or `.textStyle(_:)` (the same
/// without the colour). Where only a font fits (a `Label`, a `Text` concatenation, a widget),
/// `Font.stash` has the faces.
public enum StashTextStyle: CaseIterable, Sendable {
    /// A link's screen: the title over the summary (Title, bold).
    case detailTitle
    /// A lead card's title, as Today's first pick (Title 2, semibold).
    case cardTitle
    /// A row's title in a list: Inbox, search (Headline).
    case rowTitle
    /// A title where room is short: a small card, a widget's rows, a dense list (Subheadline,
    /// semibold).
    case compactTitle
    /// A plain list item's title, as an open tab's (Body).
    case body
    /// A row's or a card's summary (Subheadline).
    case summary
    /// The summary on a link's screen: the text the person came to read (Body, with air).
    case reading
    /// The line of facts under a title: site · 4 min · 2 hours ago (Footnote, monospaced digits).
    case meta
    /// A section header over content ("More like this") (Title 3, bold).
    case sectionHeader
    /// A screen's one big promise, such as the sign-in headline: Large Title bold, tracked tight
    /// and set close, as display type is.
    case display
    /// The sentence or two under a display line: Body, with room between lines.
    case lead
    /// A button's label (Body, semibold).
    case action
    /// A quiet line under the actions, such as a link for people without an account (Footnote).
    case fine

    var spec: Spec {
        switch self {
        case .detailTitle:
            Spec(textStyle: .title, weight: .bold)
        case .cardTitle:
            Spec(textStyle: .title2, weight: .semibold)
        case .rowTitle:
            Spec(textStyle: .headline, weight: .semibold)
        case .compactTitle:
            Spec(textStyle: .subheadline, weight: .semibold)
        case .body:
            Spec(textStyle: .body, weight: .regular)
        case .summary:
            Spec(textStyle: .subheadline, weight: .regular)
        case .reading:
            Spec(textStyle: .body, weight: .regular, lineSpacing: 4)
        case .meta:
            Spec(textStyle: .footnote, weight: .regular)
        case .sectionHeader:
            Spec(textStyle: .title3, weight: .bold)
        case .display:
            // Display lines sit about 1.1× their size apart, as close as descenders and the next
            // line's capitals allow; large type looks loose at its drawn tracking, so it closes up.
            Spec(textStyle: .largeTitle, weight: .bold, tracking: -0.6, lineHeight: 1.1)
        case .lead:
            // About 1.35× between lines, so two short lines read as one paragraph, not a list.
            Spec(textStyle: .body, weight: .regular, lineHeight: 1.35)
        case .action:
            Spec(textStyle: .body, weight: .semibold)
        case .fine:
            Spec(textStyle: .footnote, weight: .regular)
        }
    }

    /// The face, scaling with its text style.
    public var font: Font {
        let face = Font.system(spec.textStyle, weight: spec.weight)
        return self == .meta ? face.monospacedDigit() : face
    }

    /// Points of tracking: only display type closes up.
    public var tracking: CGFloat {
        spec.tracking
    }

    /// The line height as a multiple of the font's size; `nil` keeps the font's own.
    var lineHeight: AttributedString.LineHeight? {
        spec.lineHeight.map { .multiple(factor: $0) }
    }

    /// One style's numbers.
    struct Spec {
        let textStyle: Font.TextStyle
        let weight: Font.Weight
        var tracking: CGFloat = 0
        /// Points between lines on top of the font's own leading: reading text gets more.
        var lineSpacing: CGFloat = 0
        /// A line height as a multiple of the size, for display and lead text.
        var lineHeight: CGFloat?
    }
}

public extension Font {
    /// The faces of `StashTextStyle`, for where only a font fits.
    static let stash = StashFonts()
}

/// `Font.stash.cardTitle` and the rest: the faces of the app's text styles.
public struct StashFonts: Sendable {
    public var detailTitle: Font { StashTextStyle.detailTitle.font }
    public var cardTitle: Font { StashTextStyle.cardTitle.font }
    public var rowTitle: Font { StashTextStyle.rowTitle.font }
    public var compactTitle: Font { StashTextStyle.compactTitle.font }
    public var body: Font { StashTextStyle.body.font }
    public var summary: Font { StashTextStyle.summary.font }
    public var reading: Font { StashTextStyle.reading.font }
    public var meta: Font { StashTextStyle.meta.font }
    public var sectionHeader: Font { StashTextStyle.sectionHeader.font }
    public var display: Font { StashTextStyle.display.font }
    public var lead: Font { StashTextStyle.lead.font }
    public var action: Font { StashTextStyle.action.font }
    public var fine: Font { StashTextStyle.fine.font }
}

/// The colour a style is set in, on top of the font.
public enum StashTextTone: Sendable {
    /// Titles and reading text.
    case primary
    /// Meta lines and section notes.
    case secondary
}

struct StashTextModifier: ViewModifier {
    let style: StashTextStyle
    /// Nil leaves the colour to the view around it.
    let tone: StashTextTone?

    func body(content: Content) -> some View {
        let set = content
            .font(style.font)
            .tracking(style.tracking)
            .lineSpacing(style.spec.lineSpacing)
            .lineHeight(style.lineHeight)
        if let tone {
            set.foregroundStyle(Self.foreground(tone))
        } else {
            set
        }
    }

    private static func foreground(_ tone: StashTextTone) -> AnyShapeStyle {
        switch tone {
        case .primary:
            AnyShapeStyle(.primary)
        case .secondary:
            AnyShapeStyle(.secondary)
        }
    }
}

public extension View {
    /// Sets text in one of the app's styles, in `tone` when one is given; without, the colour is
    /// left to the view around it (the sign-in sets its own).
    func stashText(_ style: StashTextStyle, tone: StashTextTone? = nil) -> some View {
        modifier(StashTextModifier(style: style, tone: tone))
    }

    /// Sets text in one of the app's styles (face, tracking and leading) and leaves its colour to
    /// the view around it.
    func textStyle(_ style: StashTextStyle) -> some View {
        modifier(StashTextModifier(style: style, tone: nil))
    }

    /// Caps a reading column at `ReadingMeasure.maxWidth`, so lines never run the full width of
    /// a large phone or an iPad.
    func readingMeasure(alignment: Alignment = .leading) -> some View {
        frame(maxWidth: ReadingMeasure.maxWidth, alignment: alignment)
    }
}

/// The reading column's widest measure, in points: about 34 em of the summary's size.
public enum ReadingMeasure {
    public static let maxWidth: CGFloat = 560
}

/// "example.com · 4 min · 2 hours ago": one meta line for every screen, the parts joined by a
/// middle dot between en spaces. Set it in `.meta`, secondary.
public enum MetaLine {
    /// The separator: a middle dot set off by en spaces, as far from its words as v3 set it.
    public static let separator = "\u{2002}·\u{2002}"

    public static func text(_ parts: [String]) -> String {
        parts.filter { !$0.isEmpty }.joined(separator: separator)
    }
}

/// Text helpers that go with the styles.
public enum StashTypography {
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
