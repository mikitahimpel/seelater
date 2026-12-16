import Foundation
import StashAPI

/// The demo launch's links: the samples, a few more that share their tags (for More like this),
/// a couple that arrive with the next refreshes, and on request a long list for scrolling.
/// Every value is invented.
public enum SampleDemoLinks {
    /// The samples and their neighbours.
    public static let links: [Link] = SampleLinksService.links + related

    /// What Search remembers in the demo, newest first.
    public static let recentSearches = ["garden cities", "sourdough", "offline"]

    /// Saves that come in with the first refreshes.
    public static let arrivals: [Link] = [
        SampleLinksService.sample(
            40, "https://example.org/notes/quiet-interfaces",
            "Quiet interfaces",
            "Software that waits until it is asked, and why that feels kind.",
            .article, .new, minutesAgo: 0, tags: ["software"], picture: "quiet-desk",
            space: SampleLinksService.reading, from: SampleDevicesService.phoneID
        ),
        SampleLinksService.sample(
            41, "https://video.example.org/watch/tram-lines",
            "Tram lines that came back",
            "Three cities that tore their trams out and laid them again.",
            .video, .new, minutesAgo: 0, tags: ["cities"], picture: "tram",
            space: SampleLinksService.reading, from: SampleDevicesService.laptopID
        ),
    ]

    /// The link the demo's "+" sheet and copied-link banner save: the address, with a title made
    /// of its host.
    public static func saved(url: URL) -> Link {
        let host = url.host() ?? url.absoluteString
        return SampleLinksService.sample(
            900 + url.absoluteString.utf8.reduce(0) { ($0 + Int($1)) % 90 }, url.absoluteString,
            host, "Saved just now from this iPhone.",
            .article, .new, minutesAgo: 0, tags: [],
            space: nil, from: SampleDevicesService.phoneID
        )
    }

    /// `count` links for scrolling: the demo links, then invented ones across a handful of sites.
    public static func many(_ count: Int) -> [Link] {
        let extra = max(0, count - links.count)
        return links + (0..<extra).map(filler)
    }

    private static let related: [Link] = [
        SampleLinksService.sample(
            30, "https://example.org/field-notes/moss-and-stone",
            "Moss and stone: a slow field guide",
            "How to read an old wall by what grows on it.",
            .article, .new, minutesAgo: 60 * 24 * 21, tags: ["nature"], picture: "moss",
            space: SampleLinksService.reading
        ),
        SampleLinksService.sample(
            31, "https://example.net/essays/map-without-a-phone",
            "Finding your way without a phone",
            "Paper maps, landmarks and the pleasure of being briefly lost.",
            .article, .new, minutesAgo: 60 * 24 * 12, tags: ["travel", "essays"], picture: "paper-maps",
            space: SampleLinksService.home
        ),
        SampleLinksService.sample(
            20, "https://example.net/essays/tools-that-last",
            "Tools that last",
            "What a hammer and a text editor have in common.",
            .article, .seen, minutesAgo: 60 * 30, tags: ["software", "essays"], picture: "tools",
            space: SampleLinksService.reading
        ),
        SampleLinksService.sample(
            21, "https://docs.example.com/guides/offline-first",
            "Offline first, in practice",
            "A field guide to apps that keep working on the train.",
            .article, .seen, minutesAgo: 60 * 72, tags: ["software"], picture: "train-window",
            space: SampleLinksService.work
        ),
        SampleLinksService.sample(
            22, "https://github.com/example-owner/plain-notes",
            "plain-notes: notes as files",
            "A note-taking tool that stores every note as a text file.",
            .repo, .seen, minutesAgo: 60 * 96, tags: ["software", "tools"],
            space: SampleLinksService.work
        ),
        SampleLinksService.sample(
            23, "https://example.org/essays/patience",
            "On patience, for programmers",
            "Waiting well is a skill, and it can be practised.",
            .article, .seen, minutesAgo: 60 * 120, tags: ["essays"]
        ),
    ]

    private static let fillerSites = [
        "example.com", "example.org", "example.net", "video.example.org", "code.example.net",
        "docs.example.com", "app.example.org", "maps.example.org",
    ]

    private static let fillerTopics = [
        "Small rooms, big windows", "A field guide to moss", "The case for paper maps",
        "How bridges breathe", "Notes on slow travel", "Bread at altitude",
        "Reading in the dark", "The quiet city", "Letters about tides",
        "Making a habit stick", "Bicycles and hills", "The year of soups",
    ]

    private static func filler(_ index: Int) -> Link {
        let site = fillerSites[index % fillerSites.count]
        let topic = fillerTopics[index % fillerTopics.count]
        return SampleLinksService.sample(
            100 + index, "https://\(site)/read/\(index)",
            "\(topic), part \(index / fillerTopics.count + 1)",
            "An invented page for scrolling the demo list.",
            .article, .seen, minutesAgo: 60 * 24 * 7 + index * 90, tags: []
        )
    }
}
