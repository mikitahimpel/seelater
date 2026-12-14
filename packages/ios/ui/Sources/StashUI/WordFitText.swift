import SwiftUI

/// Text cut to `lines` lines at a word, never inside one: "what their streets got…" rather
/// than "what their streets got ri…". It measures how tall `lines` lines are in the style, then
/// shows the longest of the whole text and the text with one, two, … words fewer that fits.
public struct WordFitText: View {
    /// How many words it may drop before it settles for the system's own truncation.
    private static let maxDroppedWords = 12

    let text: String
    let lines: Int
    let style: StashTextStyle

    /// The height of `lines` lines in the style, once measured.
    @State private var measure: CGFloat?

    public init(_ text: String, lines: Int, style: StashTextStyle) {
        self.text = text
        self.lines = lines
        self.style = style
    }

    public var body: some View {
        fitted
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(alignment: .topLeading) {
                Text(Array(repeating: "Xg", count: lines).joined(separator: "\n"))
                    .textStyle(style)
                    .hidden()
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.height
                    } action: { height in
                        measure = height
                    }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
    }

    @ViewBuilder private var fitted: some View {
        if lines == 1 {
            // One line needs no measure: each candidate's width on one line decides.
            ViewThatFits(in: .horizontal) {
                ForEach(candidates, id: \.self) { candidate in
                    Text(candidate)
                        .textStyle(style)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                plain
            }
        } else if let measure {
            ViewThatFits(in: .vertical) {
                ForEach(candidates, id: \.self) { candidate in
                    Text(candidate)
                        .textStyle(style)
                        .fixedSize(horizontal: false, vertical: true)
                }
                plain
            }
            .frame(maxHeight: measure + 1, alignment: .topLeading)
        } else {
            plain
        }
    }

    private var plain: some View {
        Text(text)
            .textStyle(style)
            .lineLimit(lines)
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
