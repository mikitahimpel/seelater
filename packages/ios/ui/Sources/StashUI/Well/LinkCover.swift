import SwiftUI

/// The app's one cover for a link or a site: its picture when `image` loads, otherwise the
/// mark's well, turned copper hairline steps on dark slate falling toward a small lit core.
/// Pass the site's host as the seed: it turns, shifts and scales the steps, so sites differ and
/// all of them belong together. It fills its frame, from a 28 pt favicon to a full-width header.
///
/// The well is alive unless `.coverMotion(.still)` or Reduce Motion says otherwise: in a scroll
/// view its steps turn with the scroll and its core burns brightest at the middle of the screen;
/// it leans with the device when a `CoverTilt` is in the environment; and it tightens while a
/// `.coverPress` button around it is held.
public struct LinkCover: View {
    /// Degrees the steps turn per point the cover moves on screen.
    private static let turnPerPoint: Double = 0.06

    let seed: String
    let image: URL?
    /// Loaded when `image` fails (an avatar that is not there): the link's own picture.
    let fallbackImage: URL?
    /// The page the picture belongs to, for the site's own icon in a thumbnail of a card.
    let pageURL: String?
    /// The frame the picture is shown in (`CoverLayout`). With one, the cover also takes the
    /// frame's corners and rim, and a hero its shape from the picture. Without, it fills what it
    /// is given and clips nothing (a widget, a tile).
    let frame: CoverFrame?

    @Environment(\.coverMotion) private var motion
    @Environment(\.coverPressed) private var pressed
    @Environment(\.coverTurn) private var extraTurn
    @Environment(CoverTilt.self) private var tilt: CoverTilt?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var placement = CoverPlacement.unplaced
    @Environment(\.coverSiteIcon) private var siteIconSource
    @State private var picture: CoverPicture?
    @State private var siteIcon: CGImage?

    public init(
        seed: String, image: URL? = nil, fallbackImage: URL? = nil, pageURL: String? = nil,
        frame: CoverFrame? = nil
    ) {
        self.seed = seed
        self.image = image
        self.fallbackImage = fallbackImage
        self.pageURL = pageURL
        self.frame = frame
        // A picture seen before is drawn in the first frame, with no fade.
        if case .picture(let known) = CoverPictureCache.shared.resolution(for: Self.urls(
            image: image, fallback: fallbackImage
        )) {
            _picture = State(initialValue: known)
        }
        if let pageURL {
            _siteIcon = State(initialValue: SiteIconCache.shared.icon(forPage: pageURL))
        }
    }

    public var body: some View {
        if let frame {
            let layout = self.layout(in: frame)
            sized(cover, aspect: layout.frameAspect)
                .clipShape(CoverShape(frame))
                .overlay {
                    // Primary, not white: a light picture on a light page needs its edge drawn too.
                    CoverShape(frame).strokeBorder(.primary.opacity(0.1), lineWidth: 0.5)
                }
                .animation(.easeOut(duration: 0.25), value: layout.frameAspect)
        } else {
            cover
        }
    }

    /// `content` at `aspect` when the frame follows the picture, else as the caller sized it.
    @ViewBuilder private func sized(_ content: some View, aspect: CGFloat?) -> some View {
        if let aspect {
            content.aspectRatio(aspect, contentMode: .fit)
        } else {
            content
        }
    }

    private func layout(in frame: CoverFrame) -> CoverLayout {
        CoverLayout.layout(
            kind: picture?.kind, pictureAspect: picture?.aspect ?? 1, frame: frame
        )
    }

    private var cover: some View {
        ZStack {
            if let picture, !showsWell {
                // A picture replaces the well, so a transparent one never shows it through.
                Rectangle().fill(.quaternary)
                // The picture fills the frame it is given and never sizes it: a scaled-to-fill
                // image reports its own aspect's width, which would stretch a full-width header
                // (and the page around it) past the screen's edges.
                Color.clear
                    .overlay {
                        GeometryReader { proxy in
                            PictureInFrame(
                                picture: picture,
                                layout: layout(in: frame ?? .card),
                                frame: proxy.size,
                                siteIcon: siteIcon
                            )
                        }
                    }
                    .clipped()
                    .allowsHitTesting(false)
            } else {
                WellCanvas(seed: seed, steps: nil, pose: pose)
                    .animation(.spring(duration: 0.3, bounce: 0), value: pressed)
            }
        }
        .animation(fade, value: picture)
        .task(id: [image, fallbackImage]) {
            await showPicture()
        }
        .task(id: wantsSiteIcon ? pageURL : nil) {
            await showSiteIcon()
        }
        .onGeometryChange(for: CoverPlacement.self) { proxy in
            CoverPlacement(proxy: proxy)
        } action: { newPlacement in
            if isAlive {
                placement = newPlacement
            }
        }
        .accessibilityHidden(true)
    }

    /// A card's thumbnail is its site's icon; until that is found (or when the site has none) it is
    /// the well, as any link without a picture, never the card shrunk into a square.
    private var showsWell: Bool {
        wantsSiteIcon && siteIcon == nil
    }

    private static func urls(image: URL?, fallback: URL?) -> [URL] {
        [image, fallback].compactMap { $0 }
    }

    /// Only a picture that had to be downloaded fades in; one from memory is simply there.
    private var fade: Animation? {
        isFromMemory ? nil : .easeOut(duration: 0.2)
    }

    @State private var isFromMemory = false

    /// `image`, else `fallbackImage` when that one fails or is not a cover. A known picture is
    /// set at once; otherwise the well shows until the download is done.
    private func showPicture() async {
        let urls = Self.urls(image: image, fallback: fallbackImage)
        let cache = CoverPictureCache.shared
        switch cache.resolution(for: urls) {
        case .picture(let known):
            isFromMemory = true
            picture = known
            return
        case .none:
            isFromMemory = true
            picture = nil
            return
        case .unknown:
            break
        }
        isFromMemory = false
        picture = nil
        siteIcon = nil
        picture = await cache.picture(for: urls)
    }

    private func showSiteIcon() async {
        guard wantsSiteIcon, let pageURL else {
            return
        }
        if let known = SiteIconCache.shared.icon(forPage: pageURL) {
            siteIcon = known
            return
        }
        guard let icon = await siteIconSource(pageURL) else {
            return
        }
        SiteIconCache.shared.store(icon, forPage: pageURL)
        siteIcon = icon
    }

    private var wantsSiteIcon: Bool {
        guard let frame, case .siteIcon = layout(in: frame).treatment else {
            return false
        }
        return true
    }

    private var isAlive: Bool {
        motion == .alive && !reduceMotion
    }

    private var pose: WellPose {
        guard isAlive else {
            return WellPose(turn: extraTurn)
        }
        let tiltShift = tilt?.shift ?? .zero
        return WellPose(
            turn: extraTurn + placement.offset * Self.turnPerPoint,
            tighten: pressed ? 1 : 0,
            glow: placement.centredness,
            shift: tiltShift
        )
    }
}

/// Where a cover sits in its scroll view, rounded so scrolling a point does not redraw it.
struct CoverPlacement: Equatable {
    /// Points from the scroll view's middle, positive below it.
    var offset: Double
    /// 1 at the scroll view's middle, 0 at its edges and beyond.
    var centredness: Double

    static let unplaced = CoverPlacement(offset: 0, centredness: 0.5)

    init(offset: Double, centredness: Double) {
        self.offset = offset
        self.centredness = centredness
    }

    /// Half a phone screen's height, for lists that report no scroll view bounds (a `List`
    /// is a collection view underneath, and its cells see only the window).
    private static let fallbackHalfHeight: CGFloat = 430

    init(proxy: GeometryProxy) {
        let distance: CGFloat
        let half: CGFloat
        if let visible = proxy.bounds(of: .scrollView) {
            distance = proxy.frame(in: .scrollView).midY - visible.midY
            half = max(visible.height / 2, 1)
        } else {
            distance = proxy.frame(in: .global).midY - Self.fallbackHalfHeight
            half = Self.fallbackHalfHeight
        }
        offset = distance.rounded()
        centredness = (max(0, 1 - abs(distance) / half) * 50).rounded() / 50
    }
}

/// Whether covers move.
public enum CoverMotion: Sendable {
    /// Scroll turn, tilt, press and core light.
    case alive
    /// The seeded well only, as in a widget or a screenshot.
    case still
}

/// The device's lean, smoothed, for covers to follow. The app feeds it from the motion sensors
/// (`StashPlatform.DeviceTilt`) and puts it in the environment; covers read only `shift`, so
/// only they redraw as it changes.
@MainActor @Observable
public final class CoverTilt {
    /// -1 to 1 on each axis.
    public var shift: CGSize = .zero

    public init() {}
}

/// A button style for a card with a cover: the card sinks 2.5% while held and the well inside
/// it tightens, then both spring back on release.
public struct CoverPressStyle: ButtonStyle {
    /// How far the card sinks while held.
    private static let pressedScale: CGFloat = 0.975

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .environment(\.coverPressed, configuration.isPressed)
            .scaleEffect(configuration.isPressed ? Self.pressedScale : 1)
            .animation(.spring(duration: 0.3, bounce: 0), value: configuration.isPressed)
    }
}

public extension ButtonStyle where Self == CoverPressStyle {
    static var coverPress: CoverPressStyle { CoverPressStyle() }
}

public extension View {
    /// Whether the covers inside move.
    func coverMotion(_ motion: CoverMotion) -> some View {
        environment(\.coverMotion, motion)
    }

    /// Turns the covers inside by `degrees` more, for motion the cover can't see itself (a
    /// header's own scroll, a pull).
    func coverTurn(_ degrees: Double) -> some View {
        environment(\.coverTurn, degrees)
    }

    /// Holds the covers inside pressed, for a card whose press is not a `CoverPressStyle`.
    func coverPressed(_ pressed: Bool) -> some View {
        environment(\.coverPressed, pressed)
    }

    /// A cover's rim: a faint light edge, so a dark cover keeps its shape on a black screen.
    /// Clip the view to `shape` first.
    func coverRim(_ shape: some InsettableShape) -> some View {
        overlay {
            // Primary, not white: a light picture on a light page needs its edge drawn too.
            shape.strokeBorder(.primary.opacity(0.1), lineWidth: 0.5)
        }
    }
}

/// Finds a site's own icon for a page's url (`StashPlatform.SiteIconLoader`); the app provides it.
public typealias CoverSiteIconSource = @Sendable (String) async -> CGImage?

extension EnvironmentValues {
    /// Where a thumbnail of a card gets its site's icon. None by default: the card is shown whole.
    @Entry public var coverSiteIcon: CoverSiteIconSource = { _ in nil }
    @Entry var coverMotion: CoverMotion = .alive
    @Entry var coverPressed = false
    @Entry var coverTurn: Double = 0
}

#Preview("Covers") {
    let hosts = [
        "example.com",
        "video.example.org",
        "code.example.net",
        "app.example.org",
        "maps.example.org",
        "docs.example.com",
    ]
    ScrollView {
        VStack(spacing: 16) {
            LinkCover(seed: hosts[0])
                .aspectRatio(4 / 3, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 28, style: .continuous))
            HStack {
                ForEach(hosts, id: \.self) { host in
                    LinkCover(seed: host)
                        .frame(width: 44, height: 44)
                        .clipShape(.rect(cornerRadius: 10, style: .continuous))
                }
            }
        }
        .padding()
    }
}
