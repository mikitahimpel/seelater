#if DEBUG
import StashUI
import SwiftUI
import UIKit

/// Every sample picture in every frame, to judge the cover framework at a glance. With
/// `-demo -cover-gallery`; `-cover-gallery-folder <path>` adds every picture in a folder (real
/// ones, kept out of git). The committed samples are drawn in code.
struct CoverGalleryView: View {
    static let argument = "-cover-gallery"
    static let folderArgument = "-cover-gallery-folder"

    private static let thumbnailSide: CGFloat = 64
    private static let cardSize = CGSize(width: 156, height: 116)

    @State private var samples = CoverSamples.all().dropFirst(CoverSamples.skipped).map { $0 }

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
                            // The same, for a site that has no icon.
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
                    }
                }
            }
            .padding(16)
        }
        .environment(\.coverSiteIcon) { _ in CoverSamples.siteIcon() }
    }
}

struct CoverSample: Identifiable {
    let name: String
    let url: URL?
    var id: String { name }
}

/// The sample pictures, written once as PNG files so `LinkCover` loads them as it loads any url.
enum CoverSamples {
    /// With `-cover-gallery-skip <n>`: starts at the n-th sample, to screenshot the gallery in pages.
    static var skipped: Int {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-cover-gallery-skip"),
            arguments.indices.contains(index + 1)
        else {
            return 0
        }
        return Int(arguments[index + 1]) ?? 0
    }

    static func all() -> [CoverSample] {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "cover-gallery", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var samples = synthetic.map { name, size, draw in
            let url = folder.appending(path: "\(name).png")
            let image = UIGraphicsImageRenderer(
                size: size, format: pixelFormat
            ).image { draw($0.cgContext, size) }
            try? image.pngData()?.write(to: url)
            return CoverSample(name: name, url: url)
        }
        samples += realPictures()
        return samples
    }

    /// A 32×32 icon on a flat colour, as a site's own icon is.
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
    ]

    /// A sky-to-ground gradient with a lit round subject, as a photo has a subject off centre.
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

    /// Text lines as bars on a flat background, with a coloured strip along the bottom, as a
    /// repository's preview card has.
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

    /// A white card whose content sits in the middle in wide empty margins, as a repository's
    /// preview card does.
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

    /// A 4:3 frame with black bars above and below a 16:9 picture, as a video thumbnail has.
    private static let letterboxed: Drawing = { context, size in
        UIColor.black.setFill()
        context.fill(CGRect(origin: .zero, size: size))
        let bar: CGFloat = 45
        context.saveGState()
        context.translateBy(x: 0, y: bar)
        photo(subjectX: 0.35)(context, CGSize(width: size.width, height: size.height - bar * 2))
        context.restoreGState()
    }

    /// A big X-shaped mark whose arms reach every side, in two flat colours: no flat edge.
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
