#if os(iOS)
import SeeLaterAPI
import SeeLaterPlatform
import SeeLaterUI
import SwiftUI
import UIKit
import WidgetKit

public struct NextToReadWidget: Widget {
    public static let kind = "next-to-read"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: NextToReadProvider()) { entry in
            NextToReadView(entry: entry)
        }
        .configurationDisplayName("Next to read")
        .description("The links picked for today in SeeLater.")
        .supportedFamilies([
            .systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline,
        ])
    }
}

public struct NextToReadEntry: TimelineEntry, Sendable {
    public let date: Date
    public let today: Today?
    public let covers: TodayCovers?

    public init(date: Date, today: Today?, covers: TodayCovers? = nil) {
        self.date = date
        self.today = today
        self.covers = covers
    }
}

struct NextToReadProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextToReadEntry {
        NextToReadEntry(date: Date(), today: SampleDigestService.today)
    }

    func getSnapshot(in context: Context, completion: @escaping (NextToReadEntry) -> Void) {
        let entry = load()
        if context.isPreview && entry.today == nil {
            completion(NextToReadEntry(date: Date(), today: SampleDigestService.today))
        } else {
            completion(entry)
        }
    }

    func getTimeline(
        in context: Context,
        completion: @escaping (Timeline<NextToReadEntry>) -> Void
    ) {
        completion(Timeline(entries: [load()], policy: .never))
    }

    private func load() -> NextToReadEntry {
        guard let configuration = try? AppConfiguration.fromMainBundle() else {
            return NextToReadEntry(date: Date(), today: nil)
        }
        let directory = try? SharedContainer.directory(
            appGroupID: configuration.appGroupID,
            named: TodayStore.folderName
        )
        guard let directory else {
            return NextToReadEntry(date: Date(), today: nil)
        }
        return NextToReadEntry(
            date: Date(),
            today: TodayStore(directory: directory).load(),
            covers: TodayCovers(directory: directory)
        )
    }
}

public struct NextToReadView: View {
    private static var mediumRows: Int { 3 }
    private static var smallCoverHeight: CGFloat { 48 }
    private static var rowCoverSide: CGFloat { 38 }

    let entry: NextToReadEntry
    let isPlaceholder: Bool

    @Environment(\.widgetFamily) private var family

    public init(entry: NextToReadEntry) {
        isPlaceholder = entry.today == nil
        self.entry = isPlaceholder
            ? NextToReadEntry(date: entry.date, today: SampleDigestService.today)
            : entry
    }

    public var body: some View {
        Group {
            if isPlaceholder {
                NextToReadSkeleton(family: family)
            } else {
                content
            }
        }
            .coverMotion(.still)
            .containerBackground(.background, for: .widget)
            .widgetURL(widgetURL)
    }

    private var picks: [TodayPick] {
        entry.today?.picks ?? []
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryInline:
            inline
        case .accessoryRectangular:
            rectangular
        case .systemMedium:
            medium
        default:
            small
        }
    }

    private var widgetURL: URL {
        guard let first = picks.first, let url = URL(string: first.url) else {
            return TodayLink.today.url
        }
        return TodayLink.open(id: first.id, url: url).url
    }

    @ViewBuilder private func cover(_ pick: TodayPick) -> some View {
        let file = entry.covers?.file(for: pick.id)
        if let file, let image = UIImage(contentsOfFile: file.path()),
            CoverPictureRules.accepts(
                pixelWidth: Int(image.size.width * image.scale),
                pixelHeight: Int(image.size.height * image.scale)
            )
        {
            Color.clear
                .overlay {
                    Image(uiImage: image)
                        .resizable()
                        .interpolation(.high)
                        .widgetAccentedRenderingMode(.fullColor)
                        .aspectRatio(image.size.width / image.size.height, contentMode: .fill)
                }
                .clipped()
        } else {
            LinkCover(seed: pick.site)
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let pick = picks.first {
                cover(pick)
                    .frame(maxWidth: .infinity)
                    .frame(height: Self.smallCoverHeight)
                    .coverShape(12)
                Text(pick.title)
                    .textStyle(.compactTitle)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let today = entry.today, today.finished > 0 {
                    WidgetProgress(today: today)
                } else {
                    TodayMeta(pick: pick)
                }
            } else if let today = entry.today, today.isCaughtUp {
                well
                    .frame(height: Self.smallCoverHeight)
                Spacer(minLength: 0)
                caughtUp(today)
            } else {
                LinkCover(seed: "nothing-waiting")
                    .frame(height: Self.smallCoverHeight)
                    .coverShape(12)
                Spacer(minLength: 0)
                nothingWaiting
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    @ViewBuilder private var medium: some View {
        if let today = entry.today, today.isCaughtUp {
            HStack(spacing: 14) {
                well
                    .frame(width: 96)
                caughtUp(today)
                Spacer(minLength: 0)
            }
        } else if picks.isEmpty {
            HStack(spacing: 14) {
                LinkCover(seed: "nothing-waiting")
                    .frame(width: 96)
                    .coverShape(14)
                nothingWaiting
                Spacer(minLength: 0)
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(picks.prefix(Self.mediumRows).enumerated()), id: \.element.id) {
                    index, pick in
                    if index > 0 {
                        Spacer(minLength: 6)
                    }
                    mediumRow(pick)
                }
                if let today = entry.today, today.finished > 0 {
                    Spacer(minLength: 6)
                    WidgetProgress(today: today)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @ViewBuilder private func mediumRow(_ pick: TodayPick) -> some View {
        let row = HStack(spacing: 12) {
            cover(pick)
                .frame(width: Self.rowCoverSide, height: Self.rowCoverSide)
                .coverShape(9)
            VStack(alignment: .leading, spacing: 1) {
                WholeWordsText(pick.title, lines: 1, style: .compactTitle)
                TodayMeta(pick: pick)
            }
            Spacer(minLength: 0)
        }
        if let url = URL(string: pick.url) {
            Link(destination: TodayLink.open(id: pick.id, url: url).url) {
                row
            }
        } else {
            row
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("Next to read")
                .font(.caption2.weight(.semibold))
                .widgetAccentable()
            if let pick = picks.first {
                Text(pick.title)
                    .font(.headline)
                    .lineLimit(2)
            } else {
                Text("Nothing waiting")
                    .font(.headline)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var inline: Text {
        guard let today = entry.today, !today.isEmpty else {
            return Text("Nothing waiting")
        }
        return Text(MetaLine.text(["\(today.picks.count) to read", "\(today.minutes) min"]))
    }

    private var well: some View {
        LinkCover(seed: "all-caught-up")
            .coverShape(14)
    }

    private func caughtUp(_ today: Today) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("All caught up")
                .font(.subheadline.weight(.semibold))
            Text(today.finished == 1 ? "1 read today" : "\(today.finished) read today")
                .textStyle(.meta)
                .foregroundStyle(.secondary)
        }
    }

    private var nothingWaiting: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Nothing waiting")
                .font(.subheadline.weight(.semibold))
            Text("Share a page to SeeLater.")
                .textStyle(.meta)
                .foregroundStyle(.secondary)
        }
    }
}

private struct WidgetProgress: View {
    let today: Today

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(today.progressLine ?? "")
                .font(.caption2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Capsule()
                .fill(.quaternary)
                .frame(height: 3)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(Color.copper)
                            .frame(width: proxy.size.width * today.progress)
                    }
                }
                .widgetAccentable()
        }
    }
}

extension View {
    fileprivate func coverShape(_ radius: CGFloat) -> some View {
        clipShape(.rect(cornerRadius: radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
            }
    }
}

#Preview("Small", as: .systemSmall) {
    NextToReadWidget()
} timeline: {
    NextToReadEntry(date: .now, today: SampleDigestService.today)
    NextToReadEntry(date: .now, today: Today(picks: [], newSinceYesterday: 0, takenAt: .now))
    NextToReadEntry(date: .now, today: nil)
}

#Preview("Medium", as: .systemMedium) {
    NextToReadWidget()
} timeline: {
    NextToReadEntry(date: .now, today: SampleDigestService.today)
    NextToReadEntry(date: .now, today: Today(picks: [], newSinceYesterday: 0, takenAt: .now))
    NextToReadEntry(date: .now, today: nil)
}

#Preview("Halfway and caught up", as: .systemMedium) {
    NextToReadWidget()
} timeline: {
    let today = SampleDigestService.today
    let halfway = today.finishing(today.picks[0].id)
    NextToReadEntry(date: .now, today: halfway)
    NextToReadEntry(
        date: .now,
        today: Today(picks: [], newSinceYesterday: 0, takenAt: .now, finished: 3)
    )
}

#Preview("Lock Screen", as: .accessoryRectangular) {
    NextToReadWidget()
} timeline: {
    NextToReadEntry(date: .now, today: SampleDigestService.today)
}
#endif
