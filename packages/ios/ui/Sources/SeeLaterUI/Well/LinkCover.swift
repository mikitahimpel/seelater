import SwiftUI

public struct LinkCover: View {
    private static let turnPerPoint: Double = 0.06

    let seed: String
    let image: URL?
    let fallbackImage: URL?
    let pageURL: String?
    let frame: CoverFrame?
    let isVideo: Bool
    let omitsWeakPicture: Bool

    @Environment(\.coverMotion) private var motion
    @Environment(\.coverPressed) private var pressed
    @Environment(\.coverTurn) private var extraTurn
    @Environment(CoverTilt.self) private var tilt: CoverTilt?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var placement = CoverPlacement.unplaced
    @Environment(\.coverSiteIcon) private var siteIconSource
    @State private var picture: CoverPicture?
    @State private var iconLookup: IconLookup?

    public init(
        seed: String, image: URL? = nil, fallbackImage: URL? = nil, pageURL: String? = nil,
        frame: CoverFrame? = nil, isVideo: Bool = false, omitsWeakPicture: Bool = false
    ) {
        self.seed = seed
        self.image = image
        self.fallbackImage = fallbackImage
        self.pageURL = pageURL
        self.frame = frame
        self.isVideo = isVideo
        self.omitsWeakPicture = omitsWeakPicture
        let urls = Self.urls(image: image, fallback: fallbackImage)
        switch CoverPictureCache.shared.resolution(for: urls) {
        case .picture(let known):
            _picture = State(initialValue: known)
        case .none:
            break
        case .unknown:
            _isResolved = State(initialValue: urls.isEmpty)
        }
        if let pageURL {
            switch SiteIconCache.shared.lookup(forPage: pageURL) {
            case .icon(let known):
                _iconLookup = State(initialValue: IconLookup(page: pageURL, icon: known))
            case .none:
                _iconLookup = State(initialValue: IconLookup(page: pageURL, icon: nil))
            case .unknown:
                break
            }
        }
    }

    public var body: some View {
        if isOmitted {
            EmptyView()
        } else if let frame {
            let namesPicture = !Self.urls(image: image, fallback: fallbackImage).isEmpty
            sized(cover, aspect: frame.aspect(namesPicture: namesPicture, isVideo: isVideo))
                .clipShape(CoverShape(frame))
                .overlay {
                    CoverShape(frame).strokeBorder(.primary.opacity(0.1), lineWidth: 0.5)
                }
        } else {
            cover
        }
    }

    @ViewBuilder private func sized(_ content: some View, aspect: CGFloat?) -> some View {
        if let aspect {
            content.aspectRatio(aspect, contentMode: .fit)
        } else {
            content
        }
    }

    private func layout(in frame: CoverFrame) -> CoverLayout {
        CoverLayout.layout(
            kind: picture?.kind, frame: frame, videoFrame: isVideo && picture?.isVideoFrame == true
        )
    }

    private var cover: some View {
        ZStack {
            if let picture {
                Rectangle().fill(.quaternary)
                Color.clear
                    .overlay {
                        GeometryReader { proxy in
                            PictureInFrame(
                                picture: picture,
                                layout: layout(in: frame ?? .card),
                                frame: proxy.size
                            )
                        }
                    }
                    .clipped()
                    .allowsHitTesting(false)
            } else if !isResolved || isLookingUpIcon {
                Rectangle().fill(SkeletonMetrics.fill)
                    .skeleton()
            } else if let siteIcon, let share = siteIconShare {
                SiteIconInCover(icon: siteIcon, share: share)
                    .allowsHitTesting(false)
            } else {
                WellCanvas(seed: seed, steps: nil, pose: pose)
                    .animation(.spring(duration: 0.3, bounce: 0), value: pressed)
            }
        }
        .animation(fade, value: picture)
        .animation(fade, value: isResolved)
        .animation(fade, value: isIconLookedUp)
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

    private var isOmitted: Bool {
        omitsWeakPicture && isResolved && !CoverPictureRules.leads(picture)
    }

    private var isLookingUpIcon: Bool {
        wantsSiteIcon && !isIconLookedUp
    }

    private var isIconLookedUp: Bool {
        iconLookup != nil && iconLookup?.page == pageURL
    }

    private var siteIcon: SiteIcon? {
        isIconLookedUp ? iconLookup?.icon : nil
    }

    private var siteIconShare: CGFloat? {
        guard case .siteIcon(let share) = layout(in: frame ?? .card).treatment else {
            return nil
        }
        return share
    }

    private static func urls(image: URL?, fallback: URL?) -> [URL] {
        [image, fallback].compactMap { $0 }
    }

    private var fade: Animation? {
        isFromMemory ? nil : .easeOut(duration: 0.2)
    }

    @State private var isFromMemory = false
    @State private var isResolved = true

    private func showPicture() async {
        let urls = Self.urls(image: image, fallback: fallbackImage)
        let cache = CoverPictureCache.shared
        switch cache.resolution(for: urls) {
        case .picture(let known):
            isFromMemory = true
            isResolved = true
            picture = known
            return
        case .none:
            isFromMemory = true
            isResolved = true
            picture = nil
            return
        case .unknown:
            break
        }
        isFromMemory = false
        isResolved = false
        picture = nil
        picture = await cache.picture(for: urls)
        isResolved = true
    }

    private func showSiteIcon() async {
        guard wantsSiteIcon, let pageURL, !isIconLookedUp else {
            return
        }
        let icon = await SiteIconCache.shared.icon(forPage: pageURL, from: siteIconSource)
        iconLookup = IconLookup(page: pageURL, icon: icon)
    }

    /// Only a link with no usable picture, in a small frame, asks for its site's icon.
    private var wantsSiteIcon: Bool {
        guard pageURL != nil, isResolved, picture == nil, let frame,
              case .siteIcon = layout(in: frame).treatment
        else {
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

struct CoverPlacement: Equatable {
    var offset: Double
    var centredness: Double

    static let unplaced = CoverPlacement(offset: 0, centredness: 0.5)

    init(offset: Double, centredness: Double) {
        self.offset = offset
        self.centredness = centredness
    }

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

public enum CoverMotion: Sendable {
    case alive
    case still
}

@MainActor @Observable
public final class CoverTilt {
    public var shift: CGSize = .zero

    public init() {}
}

public struct CoverPressStyle: ButtonStyle {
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
    func coverMotion(_ motion: CoverMotion) -> some View {
        environment(\.coverMotion, motion)
    }

    func coverTurn(_ degrees: Double) -> some View {
        environment(\.coverTurn, degrees)
    }

    func coverPressed(_ pressed: Bool) -> some View {
        environment(\.coverPressed, pressed)
    }

    func coverRim(_ shape: some InsettableShape) -> some View {
        overlay {
            shape.strokeBorder(.primary.opacity(0.1), lineWidth: 0.5)
        }
    }
}

struct IconLookup {
    let page: String
    let icon: SiteIcon?
}

struct SiteIconInCover: View {
    private static let cornerShare: CGFloat = 0.22

    let icon: SiteIcon
    let share: CGFloat

    @Environment(\.displayScale) private var scale

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height) * share
            let reach = CoverSharpness.reach(of: icon.image, scale: scale)
            let shown = min(side, reach.width, reach.height)
            ZStack {
                backdrop
                Image(decorative: icon.image, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: shown, height: shown)
                    .clipShape(.rect(cornerRadius: shown * Self.cornerShare, style: .continuous))
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    @ViewBuilder private var backdrop: some View {
        if let colour = icon.backdrop {
            Color(cgColor: colour)
        } else {
            Rectangle().fill(.quaternary)
        }
    }
}

public typealias CoverSiteIconSource = @Sendable (String) async -> CGImage?

extension EnvironmentValues {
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
