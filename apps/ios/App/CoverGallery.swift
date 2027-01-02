#if DEBUG
import SeeLaterUI
import SwiftUI
import UIKit

struct CoverGalleryView: View {
    static let argument = "-cover-gallery"
    static let folderArgument = "-cover-gallery-folder"

    private static let thumbnailSide: CGFloat = 64
    private static let cardSize = CGSize(width: 156, height: 116)

    @State private var samples = CoverSamples.shown()

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                ForEach(samples) { sample in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(sample.name)
                            .font(.footnote.monospaced())
                            .foregroundStyle(.secondary)
                        HStack(alignment: .top, spacing: 14) {
                            LinkCover(
                                seed: "example.com", image: sample.url,
                                pageURL: "https://example.com/page", frame: .thumbnail
                            )
                            .frame(width: Self.thumbnailSide, height: Self.thumbnailSide)
                            LinkCover(seed: "example.com", image: sample.url, frame: .thumbnail)
                                .frame(width: Self.thumbnailSide, height: Self.thumbnailSide)
                            LinkCover(
                                seed: "example.com", image: sample.url,
                                pageURL: "https://example.com/page", frame: .card
                            )
                            .frame(width: Self.cardSize.width, height: Self.cardSize.height)
                        }
                        LinkCover(
                            seed: "example.com", image: sample.url, frame: .hero
                        )
                        if sample.isVideo {
                            videoRow(sample)
                        }
                    }
                }
            }
            .padding(16)
        }
        .environment(\.coverSiteIcon) { _ in CoverSamples.siteIcon() }
    }

    /// The same picture as a video link's: a 16:9 tile as wide as the square, a card's tile on
    /// the card's bottom line, and a 16:9 hero.
    private func videoRow(_ sample: CoverSample) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 14) {
                RemoteThumbnail(
                    url: sample.url, seed: "example.com", side: Self.thumbnailSide, isVideo: true
                )
                LinkCover(seed: "example.com", image: sample.url, frame: .card, isVideo: true)
                    .frame(
                        width: Self.cardSize.width, height: Self.cardSize.height,
                        alignment: .bottom
                    )
            }
            LinkCover(seed: "example.com", image: sample.url, frame: .hero, isVideo: true)
        }
    }
}

struct CoverSample: Identifiable {
    let name: String
    let url: URL?
    var id: String { name }

    /// A sample named `video-…` is also shown as a video link's picture.
    var isVideo: Bool { name.hasPrefix("video-") }
}

enum CoverSamples {
    static var skipped: Int {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-cover-gallery-skip"),
            arguments.indices.contains(index + 1)
        else {
            return 0
        }
        return Int(arguments[index + 1]) ?? 0
    }

    /// `-cover-gallery-only a,b` shows only the named samples, in that order.
    static var only: [String]? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-cover-gallery-only"),
            arguments.indices.contains(index + 1)
        else {
            return nil
        }
        return arguments[index + 1].split(separator: ",").map(String.init)
    }

    static func shown() -> [CoverSample] {
        let samples = all()
        guard let only else {
            return Array(samples.dropFirst(skipped))
        }
        return only.compactMap { name in samples.first { $0.name == name } }
    }

    /// A sample named `…-jpeg` is saved as a JPEG, so compression noise reaches the rules.
    private static let jpegQuality: CGFloat = 0.7

    static func all() -> [CoverSample] {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "cover-gallery", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var samples = synthetic.map { name, size, draw in
            let isJPEG = name.hasSuffix("-jpeg")
            let url = folder.appending(path: "\(name).\(isJPEG ? "jpg" : "png")")
            let image = UIGraphicsImageRenderer(
                size: size, format: pixelFormat
            ).image { draw($0.cgContext, size) }
            let data = isJPEG ? image.jpegData(compressionQuality: jpegQuality) : image.pngData()
            try? data?.write(to: url)
            return CoverSample(name: name, url: url)
        }
        samples += realPictures()
        return samples
    }

    static func siteIcon() -> CGImage? {
        let size = CGSize(width: 64, height: 64)
        return UIGraphicsImageRenderer(size: size, format: pixelFormat).image { context in
            UIColor(red: 0.85, green: 0.45, blue: 0.2, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor.white.setFill()
            context.cgContext.fillEllipse(in: CGRect(x: 16, y: 16, width: 32, height: 32))
        }.cgImage
    }

    private static var pixelFormat: UIGraphicsImageRendererFormat {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return format
    }

    private static func realPictures() -> [CoverSample] {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: CoverGalleryView.folderArgument),
            arguments.indices.contains(index + 1)
        else {
            return []
        }
        let folder = URL(filePath: arguments[index + 1], directoryHint: .isDirectory)
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil
        )) ?? []
        return files.filter { ["png", "jpg", "jpeg"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { CoverSample(name: $0.lastPathComponent, url: $0) }
    }

    private typealias Drawing = @Sendable (CGContext, CGSize) -> Void
    private static let synthetic: [(String, CGSize, Drawing)] = [
        ("photo-subject-left", CGSize(width: 960, height: 640), photo(subjectX: 0.22)),
        ("photo-wide-16x9", CGSize(width: 1280, height: 720), photo(subjectX: 0.7)),
        ("text-card-2x1-white", CGSize(width: 1200, height: 600), textCard(dark: false)),
        ("text-card-wide-margins", CGSize(width: 1200, height: 600), marginCard),
        ("text-card-dark", CGSize(width: 1200, height: 630), textCard(dark: true)),
        ("letterboxed-4x3", CGSize(width: 480, height: 360), letterboxed),
        ("logo-on-white", CGSize(width: 600, height: 600), logoOnWhite),
        ("tall-photo", CGSize(width: 600, height: 1000), photo(subjectX: 0.5, subjectY: 0.2)),
        ("wordmark-black-on-white", CGSize(width: 800, height: 800), wordmark(ink: 0, paper: 1)),
        ("wordmark-white-on-black", CGSize(width: 800, height: 800), wordmark(ink: 1, paper: 0)),
        ("tiny-favicon", CGSize(width: 32, height: 32), logoOnWhite),
        ("tall-drawing-caption-top", CGSize(width: 900, height: 1200), captionedDrawing),
        ("card-between-white-bars-jpeg", CGSize(width: 800, height: 1420), cardBetweenWhiteBars),
        ("photo-wide-2x1", CGSize(width: 1400, height: 700), photo(subjectX: 0.6)),
        ("sharing-card-headline", CGSize(width: 1200, height: 630), sharingCard),
        ("video-16x9-dark-studio-jpeg", CGSize(width: 1280, height: 720), videoFrame(bar: 0)),
        ("video-4x3-bars-jpeg", CGSize(width: 480, height: 360), videoFrame(bar: 45)),
    ]

    /// A video's designed thumbnail: a dark studio across the top, a face on the left and a
    /// title reaching the right edge; with `bar`, black bars above and below (4:3 `hqdefault`).
    private static func videoFrame(bar: CGFloat) -> Drawing {
        { context, size in
            UIColor.black.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let frame = CGRect(x: 0, y: bar, width: size.width, height: size.height - 2 * bar)
            UIColor(red: 0.3, green: 0.35, blue: 0.5, alpha: 1).setFill()
            context.fill(frame)
            UIColor(white: 0.02, alpha: 1).setFill()
            context.fill(CGRect(x: 0, y: frame.minY, width: frame.width, height: frame.height / 3))
            UIColor(red: 0.95, green: 0.8, blue: 0.65, alpha: 1).setFill()
            context.fillEllipse(in: CGRect(
                x: frame.width * 0.06, y: frame.minY + frame.height * 0.15,
                width: frame.width * 0.25, height: frame.height * 0.55
            ))
            UIColor(red: 0.98, green: 0.85, blue: 0.1, alpha: 1).setFill()
            context.fill(CGRect(
                x: frame.width * 0.42, y: frame.minY + frame.height * 0.55,
                width: frame.width * 0.58, height: frame.height * 0.22
            ))
            UIColor.white.setFill()
            context.fill(CGRect(
                x: frame.width * 0.42, y: frame.maxY - frame.height * 0.12,
                width: frame.width * 0.5, height: frame.height * 0.08
            ))
        }
    }

    /// A shop's product picture: a light grey card with a caption at the top, two rods and a
    /// footnote, between white bars above and below.
    private static let cardBetweenWhiteBars: Drawing = { context, size in
        let bar: CGFloat = 180
        UIColor.white.setFill()
        context.fill(CGRect(origin: .zero, size: size))
        UIColor(red: 0.94, green: 0.937, blue: 0.925, alpha: 1).setFill()
        context.fill(CGRect(x: 0, y: bar, width: size.width, height: size.height - bar * 2))
        UIColor(white: 0.15, alpha: 1).setFill()
        context.fill(CGRect(x: size.width / 2 - 80, y: bar + 60, width: 160, height: 40))
        for x in [size.width / 2 - 40, size.width / 2 + 40] {
            context.fill(CGRect(x: x, y: bar + 240, width: 5, height: 560))
            context.fill(CGRect(x: x - 10, y: bar + 240, width: 25, height: 5))
            context.fill(CGRect(x: x - 10, y: bar + 795, width: 25, height: 5))
        }
        UIColor(white: 0.3, alpha: 1).setFill()
        context.fill(CGRect(x: 180, y: size.height - bar - 90, width: size.width - 360, height: 18))
    }

    /// A site's sharing picture: a dark ground with a large headline, a line of text and a mark.
    private static let sharingCard: Drawing = { context, size in
        UIColor(red: 0.1, green: 0.12, blue: 0.2, alpha: 1).setFill()
        context.fill(CGRect(origin: .zero, size: size))
        UIColor.white.setFill()
        context.fill(CGRect(x: 90, y: 180, width: size.width * 0.62, height: 80))
        context.fill(CGRect(x: 90, y: 290, width: size.width * 0.45, height: 80))
        UIColor(white: 0.65, alpha: 1).setFill()
        context.fill(CGRect(x: 90, y: 420, width: size.width * 0.5, height: 24))
        UIColor(red: 0.85, green: 0.45, blue: 0.2, alpha: 1).setFill()
        context.fillEllipse(in: CGRect(x: 90, y: 70, width: 56, height: 56))
    }

    private static func photo(subjectX: CGFloat, subjectY: CGFloat = 0.55) -> Drawing {
        { context, size in
            let colors = [
                UIColor(red: 0.25, green: 0.45, blue: 0.7, alpha: 1).cgColor,
                UIColor(red: 0.85, green: 0.7, blue: 0.5, alpha: 1).cgColor,
                UIColor(red: 0.2, green: 0.3, blue: 0.2, alpha: 1).cgColor,
            ]
            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray,
                locations: [0, 0.6, 1]
            )!
            context.drawLinearGradient(
                gradient, start: .zero, end: CGPoint(x: size.width * 0.3, y: size.height),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
            let radius = min(size.width, size.height) * 0.16
            let centre = CGPoint(x: size.width * subjectX, y: size.height * subjectY)
            UIColor(red: 1, green: 0.93, blue: 0.75, alpha: 1).setFill()
            context.fillEllipse(in: CGRect(
                x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2
            ))
            UIColor(white: 0.15, alpha: 1).setFill()
            context.fill(CGRect(
                x: centre.x - radius * 0.6, y: centre.y + radius * 1.4,
                width: radius * 1.2, height: radius * 0.4
            ))
        }
    }

    private static func textCard(dark: Bool) -> Drawing {
        { context, size in
            (dark ? UIColor(red: 0.08, green: 0.09, blue: 0.12, alpha: 1) : .white).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            (dark ? UIColor.white : UIColor(white: 0.1, alpha: 1)).setFill()
            context.fill(CGRect(x: 80, y: 150, width: size.width * 0.55, height: 64))
            UIColor(white: dark ? 0.6 : 0.45, alpha: 1).setFill()
            for line in 0..<3 {
                context.fill(CGRect(
                    x: 80, y: 250 + CGFloat(line) * 44, width: size.width * 0.62, height: 20
                ))
            }
            UIColor(red: 0.85, green: 0.45, blue: 0.2, alpha: 1).setFill()
            context.fill(CGRect(x: 0, y: size.height - 16, width: size.width * 0.7, height: 16))
            UIColor(red: 0.3, green: 0.5, blue: 0.8, alpha: 1).setFill()
            context.fill(CGRect(x: size.width * 0.7, y: size.height - 16, width: size.width * 0.3, height: 16))
        }
    }

    private static let captionedDrawing: Drawing = { context, size in
        UIColor(red: 0.94, green: 0.937, blue: 0.925, alpha: 1).setFill()
        context.fill(CGRect(origin: .zero, size: size))
        UIColor(white: 0.12, alpha: 1).setFill()
        context.fill(CGRect(x: 340, y: 50, width: 220, height: 56))
        for x in [380.0, 520.0] {
            context.fill(CGRect(x: x, y: 230, width: 5, height: 820))
            context.fill(CGRect(x: x - 10, y: 230, width: 25, height: 5))
            context.fill(CGRect(x: x - 10, y: 1045, width: 25, height: 5))
        }
    }

    private static let marginCard: Drawing = { context, size in
        UIColor.white.setFill()
        context.fill(CGRect(origin: .zero, size: size))
        UIColor(white: 0.1, alpha: 1).setFill()
        context.fill(CGRect(x: 300, y: 190, width: 330, height: 48))
        UIColor(white: 0.5, alpha: 1).setFill()
        for line in 0..<3 {
            context.fill(CGRect(x: 300, y: 270 + CGFloat(line) * 34, width: 520, height: 16))
        }
        UIColor(red: 0.3, green: 0.5, blue: 0.8, alpha: 1).setFill()
        context.fill(CGRect(x: 760, y: 190, width: 140, height: 140))
        UIColor(red: 0.85, green: 0.45, blue: 0.2, alpha: 1).setFill()
        context.fill(CGRect(x: 300, y: 390, width: 600, height: 14))
    }

    private static let letterboxed: Drawing = { context, size in
        UIColor.black.setFill()
        context.fill(CGRect(origin: .zero, size: size))
        let bar: CGFloat = 45
        context.saveGState()
        context.translateBy(x: 0, y: bar)
        photo(subjectX: 0.35)(context, CGSize(width: size.width, height: size.height - bar * 2))
        context.restoreGState()
    }

    private static func wordmark(ink: CGFloat, paper: CGFloat) -> Drawing {
        { context, size in
            UIColor(white: paper, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor(white: ink, alpha: 1).setFill()
            let width = size.width
            let height = size.height
            context.move(to: .zero)
            context.addLine(to: CGPoint(x: width * 0.3, y: 0))
            context.addLine(to: CGPoint(x: width, y: height))
            context.addLine(to: CGPoint(x: width * 0.7, y: height))
            context.fillPath()
            context.move(to: CGPoint(x: 0, y: height))
            context.addLine(to: CGPoint(x: width * 0.3, y: height))
            context.addLine(to: CGPoint(x: width, y: 0))
            context.addLine(to: CGPoint(x: width * 0.7, y: 0))
            context.fillPath()
        }
    }

    private static let logoOnWhite: Drawing = { context, size in
        UIColor.white.setFill()
        context.fill(CGRect(origin: .zero, size: size))
        UIColor(red: 0.85, green: 0.45, blue: 0.2, alpha: 1).setFill()
        let side = size.width * 0.34
        UIBezierPath(
            roundedRect: CGRect(
                x: (size.width - side) / 2, y: (size.height - side) / 2, width: side, height: side
            ),
            cornerRadius: side * 0.22
        ).fill()
    }
}
#endif
