import SwiftUI

public enum SeeLaterTextStyle: CaseIterable, Sendable {
    case detailTitle
    case cardTitle
    case rowTitle
    case compactTitle
    case body
    case summary
    case reading
    case meta
    case sectionHeader
    case display
    case lead
    case action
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
            Spec(textStyle: .largeTitle, weight: .bold, tracking: -0.6, lineHeight: 1.1)
        case .lead:
            Spec(textStyle: .body, weight: .regular, lineHeight: 1.35)
        case .action:
            Spec(textStyle: .body, weight: .semibold)
        case .fine:
            Spec(textStyle: .footnote, weight: .regular)
        }
    }

    public var font: Font {
        let face = Font.system(spec.textStyle, weight: spec.weight)
        return self == .meta ? face.monospacedDigit() : face
    }

    public var tracking: CGFloat {
        spec.tracking
    }

    var lineHeight: AttributedString.LineHeight? {
        spec.lineHeight.map { .multiple(factor: $0) }
    }

    struct Spec {
        let textStyle: Font.TextStyle
        let weight: Font.Weight
        var tracking: CGFloat = 0
        var lineSpacing: CGFloat = 0
        var lineHeight: CGFloat?
    }
}

public extension Font {
    static let seeLater = SeeLaterFonts()
}

public struct SeeLaterFonts: Sendable {
    public var detailTitle: Font { SeeLaterTextStyle.detailTitle.font }
    public var cardTitle: Font { SeeLaterTextStyle.cardTitle.font }
    public var rowTitle: Font { SeeLaterTextStyle.rowTitle.font }
    public var compactTitle: Font { SeeLaterTextStyle.compactTitle.font }
    public var body: Font { SeeLaterTextStyle.body.font }
    public var summary: Font { SeeLaterTextStyle.summary.font }
    public var reading: Font { SeeLaterTextStyle.reading.font }
    public var meta: Font { SeeLaterTextStyle.meta.font }
    public var sectionHeader: Font { SeeLaterTextStyle.sectionHeader.font }
    public var display: Font { SeeLaterTextStyle.display.font }
    public var lead: Font { SeeLaterTextStyle.lead.font }
    public var action: Font { SeeLaterTextStyle.action.font }
    public var fine: Font { SeeLaterTextStyle.fine.font }
}

public enum SeeLaterTextTone: Sendable {
    case primary
    case secondary
}

struct SeeLaterTextModifier: ViewModifier {
    let style: SeeLaterTextStyle
    let tone: SeeLaterTextTone?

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

    private static func foreground(_ tone: SeeLaterTextTone) -> AnyShapeStyle {
        switch tone {
        case .primary:
            AnyShapeStyle(.primary)
        case .secondary:
            AnyShapeStyle(.secondary)
        }
    }
}

public extension View {
    func seeLaterText(_ style: SeeLaterTextStyle, tone: SeeLaterTextTone? = nil) -> some View {
        modifier(SeeLaterTextModifier(style: style, tone: tone))
    }

    func textStyle(_ style: SeeLaterTextStyle) -> some View {
        modifier(SeeLaterTextModifier(style: style, tone: nil))
    }

    func readingMeasure(alignment: Alignment = .leading) -> some View {
        frame(maxWidth: ReadingMeasure.maxWidth, alignment: alignment)
    }
}

public enum ReadingMeasure {
    public static let maxWidth: CGFloat = 560
}

public enum MetaLine {
    public static let separator = "\u{2002}·\u{2002}"

    public static func text(_ parts: [String]) -> String {
        parts.filter { !$0.isEmpty }.joined(separator: separator)
    }
}

public enum SeeLaterTypography {
    public static func title(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let lastSpace = trimmed.lastIndex(of: " ") else {
            return trimmed
        }
        let lastWord = trimmed[trimmed.index(after: lastSpace)...]
        guard lastWord.count <= 12 else {
            return trimmed
        }
        return trimmed.replacingCharacters(in: lastSpace...lastSpace, with: "\u{00A0}")
    }
}

public struct WholeWordsText: View {
    private static let maxCandidates = 40

    let text: String
    let lines: Int
    let style: SeeLaterTextStyle
    let tone: SeeLaterTextTone

    public init(
        _ text: String,
        lines: Int,
        style: SeeLaterTextStyle,
        tone: SeeLaterTextTone = .primary
    ) {
        self.text = text
        self.lines = lines
        self.style = style
        self.tone = tone
    }

    public var body: some View {
        WholeWordsLayout {
            Text(Array(repeating: "Hg", count: lines).joined(separator: "\n"))
                .seeLaterText(style, tone: tone)
            ForEach(Self.candidates(for: text), id: \.self) { candidate in
                Text(candidate)
                    .seeLaterText(style, tone: tone)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }

    static func candidates(for text: String) -> [String] {
        let words = text.split(separator: " ")
        var result = [text]
        var count = words.count - 1
        while count > 0, result.count < maxCandidates {
            var shortened = words[0..<count].joined(separator: " ")
            while let last = shortened.last, ",;:.-–—".contains(last) {
                shortened.removeLast()
            }
            result.append(shortened + "…")
            count -= 1
        }
        return result
    }
}

struct WholeWordsLayout: Layout {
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
