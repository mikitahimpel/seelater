#if os(iOS)
import StashAPI
import StashPlatform
import StashUI
import SwiftUI
import UIKit
import WidgetKit

/// The "Next to read" widget: the top of Today on the Home Screen (small and medium) and the Lock
/// Screen (rectangular and inline). It draws only from the snapshot and the pictures the app
/// writes to the App Group, so it needs no network and no token; the app asks WidgetKit to
/// redraw it after each write.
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
    /// `nil` when the app has written nothing yet, or signed out.
    public let today: Today?
    /// The saved pictures; `nil` in the gallery's samples and in previews, which draw the
    /// abstract covers.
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
        // The widget gallery shows the samples until the app has written a snapshot.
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
        // One entry, kept until the app writes a new snapshot and reloads the timeline.
        completion(Timeline(entries: [load()], policy: .never))
    }

    /// The snapshot in the App Group folder of the widget's Info.plist; nothing without one (an
    /// unsigned build), and the widget shows nothing waiting.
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

/// What the widget draws in each family: covers first, as in Today.
public struct NextToReadView: View {
    /// The most rows a medium widget fits without crowding.
    private static var mediumRows: Int { 3 }
    /// A small widget's cover, in points: a wide band over the title.
    private static var smallCoverHeight: CGFloat { 48 }
    /// A medium row's cover, in points: three of them fill the widget's height.
    private static var rowCoverSide: CGFloat { 38 }

    let entry: NextToReadEntry

    @Environment(\.widgetFamily) private var family

    public init(entry: NextToReadEntry) {
        self.entry = entry
    }

    public var body: some View {
        content
            // A widget draws once: its covers keep still.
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

    /// A tap anywhere opens the first pick; a medium widget's rows each open their own.
    private var widgetURL: URL {
        guard let first = picks.first, let url = URL(string: first.url) else {
            return TodayLink.today.url
        }
        return TodayLink.open(id: first.id, url: url).url
    }

    /// The pick's saved picture, or its abstract cover.
    @ViewBuilder private func cover(_ pick: TodayPick) -> some View {
        let file = entry.covers?.file(for: pick.id)
        if let file, let image = UIImage(contentsOfFile: file.path()),
            CoverPictureRules.accepts(
                pixelWidth: Int(image.size.width * image.scale),
                pixelHeight: Int(image.size.height * image.scale)
            )
        {
            // Aspect-fill in a clear frame that clips, so the picture never sizes its cover.
            Color.clear
                .overlay {
                    Image(uiImage: image)
                        .resizable()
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
                    // The title takes its lines before the gap above the site gives way.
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
                // A read pick leaves its row; the line at the bottom shows how far the day is.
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

    /// The well at the end of the day: the mark's steps around a lit core.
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

/// "1 of 3 read" over a thin copper line: the day's links filling the well.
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
    /// A cover's rounded corners, with a hairline edge so a dark cover keeps its shape on the
    /// widget's dark background.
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
    NextToReadEntry(date: .now, today: nil)
}

#Preview("Medium", as: .systemMedium) {
    NextToReadWidget()
} timeline: {
    NextToReadEntry(date: .now, today: SampleDigestService.today)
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
