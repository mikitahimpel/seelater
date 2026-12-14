import SwiftUI

/// Text cut to `lines` lines at a word, never inside one: "what their streets got…" rather
/// than "what their streets got ri…". It measures, at the width it is given, how tall `lines`
/// lines are and how tall the whole text and each shorter version (one, two, … words fewer, with
/// an ellipsis) would be, and shows the longest that fits.
public struct WordFitText: View {
    /// How many words it may drop before it settles for the system's own truncation.
    private static let maxDroppedWords = 12
    /// Room for rounding: a candidate this much taller than the limit still fits.
    private static let slack: CGFloat = 1

    let text: String
    let lines: Int
    let style: StashTextStyle

    /// The width the text is given, once laid out.
    @State private var width: CGFloat?
    /// The height of `lines` lines in the style.
    @State private var limit: CGFloat?
    /// Each candidate's height at `width`, by its index in `candidates`.
    @State private var heights: [Int: CGFloat] = [:]

    public init(_ text: String, lines: Int, style: StashTextStyle) {
        self.text = text
        self.lines = lines
        self.style = style
    }

    public var body: some View {
        shown
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { newWidth in
                width = newWidth
            }
            .background(alignment: .topLeading) {
                measures
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
    }

    @ViewBuilder private var shown: some View {
        if lines == 1 {
            // One line needs no measures, so it also works where nothing re-renders (a
            // widget): each candidate's width on one line decides.
            ViewThatFits(in: .horizontal) {
                ForEach(candidates, id: \.self) { candidate in
                    Text(candidate)
                        .textStyle(style)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                Text(text)
                    .textStyle(style)
                    .lineLimit(1)
            }
        } else if let index = chosenIndex {
            Text(candidates[index])
                .textStyle(style)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Text(text)
                .textStyle(style)
                .lineLimit(lines)
        }
    }

    /// The first candidate, longest first, whose height fits `lines` lines.
    private var chosenIndex: Int? {
        guard let limit, heights.count == candidates.count else {
            return nil
        }
        return candidates.indices.first { index in
            (heights[index] ?? .infinity) <= limit + Self.slack
        }
    }

    /// Hidden measures, each at its own height: `fixedSize` keeps the background's size, which
    /// is the text's, from squeezing them.
    private var measures: some View {
        ZStack(alignment: .topLeading) {
            Text(Array(repeating: "Xg", count: lines).joined(separator: "\n"))
                .textStyle(style)
                .fixedSize()
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { height in
                    limit = height
                }
            if let width {
                ForEach(Array(candidates.enumerated()), id: \.offset) { index, candidate in
                    Text(candidate)
                        .textStyle(style)
                        .frame(width: width, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .onGeometryChange(for: CGFloat.self) { proxy in
                            proxy.size.height
                        } action: { height in
                            heights[index] = height
                        }
                }
            }
        }
        .hidden()
        .accessibilityHidden(true)
    }

    /// The whole text, then the text with one, two, … words fewer and an ellipsis.
    private var candidates: [String] {
        let words = text.split(separator: " ", omittingEmptySubsequences: true)
        var result = [text]
        let fewest = max(1, words.count - Self.maxDroppedWords)
        var count = words.count - 1
        while count >= fewest {
            let kept = words.prefix(count).joined(separator: " ")
            let trimmed = kept.trimmingCharacters(in: CharacterSet(charactersIn: ",;:—–-"))
            result.append(trimmed + "…")
            count -= 1
        }
        return result
    }
}
