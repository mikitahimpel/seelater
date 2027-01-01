import Foundation
import SeeLaterPlatform

public enum SampleTabs {
    struct Entry {
        let url: String
        let title: String
        let device: Int
        let ageDays: Double
    }

    public static let topics: [String: String] = [
        "linenhouse.example": "Linen House order",
        "parcelpath.example": "Parcel tracking",
        "lockerbox.example": "Parcel tracking",
        "shipfast.example": "Parcel tracking",
        "buildmart.example": "Home renovation",
        "nordhome.example": "Home renovation",
        "diyguide.example": "Home renovation",
        "ledgerline.example": "Fintech jobs",
        "fintechjobs.example": "Fintech jobs",
        "designjobs.example": "Design engineer jobs",
        "webflowjobs.example": "Design engineer jobs",
        "swiftdocs.example": "Learning SwiftUI",
        "swiftforum.example": "Learning SwiftUI",
        "recipes.example": "Weeknight dinners",
        "flights.example": "Trip to Lisbon",
        "stays.example": "Trip to Lisbon",
    ]

    public static func groupingModel(delay: Duration = .zero) -> FakeTabGrouping {
        FakeTabGrouping(delay: delay) { tabs in
            var byTopic: [String: [String]] = [:]
            for tab in tabs {
                if let topic = topics[tab.host] {
                    byTopic[topic, default: []].append(tab.id)
                }
            }
            return byTopic.keys.sorted().map { TabGroupSuggestion(name: $0, tabIDs: byTopic[$0] ?? []) }
        }
    }

    static let all: [Entry] = rows.enumerated().map { index, row in
        Entry(
            url: "https://\(row.0)/page-\(index + 1)",
            title: row.1,
            device: row.2,
            ageDays: row.3
        )
    }

    // swiftlint:disable line_length
    private static let rows: [(String, String, Int, Double)] = [
        ("swiftdocs.example", "SwiftUI documentation", 0, 0.2),
        ("linenhouse.example", "Order #48213 — Linen House", 0, 1),
        ("linenhouse.example", "Relaxed linen shirt — Linen House", 0, 3),
        ("linenhouse.example", "Merino knitwear — Linen House", 0, 9),
        ("linenhouse.example", "Returns and exchanges — Linen House", 1, 2),
        ("linenhouse.example", "Your bag (3) — Linen House", 1, 2),
        ("parcelpath.example", "Track parcel 0158 4429 — ParcelPath", 0, 0.5),
        ("parcelpath.example", "Your parcel is out for delivery", 1, 1),
        ("parcelpath.example", "Change the delivery date — ParcelPath", 0, 20),
        ("lockerbox.example", "Where is my parcel? — LockerBox", 1, 1),
        ("lockerbox.example", "Parcel locker 04, Riverside", 1, 18),
        ("shipfast.example", "Order tracking — ShipFast", 0, 25),
        ("buildmart.example", "Interior wall paint, white, 10 l — BuildMart", 0, 4),
        ("buildmart.example", "Bathroom tiles 60×60 — BuildMart", 0, 6),
        ("buildmart.example", "Basin mixer taps — BuildMart", 0, 6),
        ("buildmart.example", "Oak laminate flooring — BuildMart", 1, 16),
        ("buildmart.example", "Cordless drill 18 V — BuildMart", 0, 30),
        ("nordhome.example", "Kitchen planner — Nord Home", 0, 8),
        ("nordhome.example", "Bathroom vanity unit — Nord Home", 1, 8),
        ("diyguide.example", "Skirting boards: a beginner's guide", 0, 22),
        ("diyguide.example", "How to lay floor tiles, step by step", 0, 22),
        ("ledgerline.example", "Senior Product Engineer — Ledgerline careers", 0, 2),
        ("ledgerline.example", "Frontend Engineer, Trading — Ledgerline", 0, 2),
        ("ledgerline.example", "Design Engineer — Ledgerline", 1, 5),
        ("ledgerline.example", "Life at Ledgerline", 0, 40),
        ("fintechjobs.example", "Fintech jobs in Europe — remote", 0, 7),
        ("fintechjobs.example", "Staff Engineer, Payments — Northwind Pay", 0, 7),
        ("fintechjobs.example", "Mobile Engineer (iOS) — Ledgerly", 1, 15),
        ("designjobs.example", "Design Engineer — Fieldnote (remote)", 0, 3),
        ("designjobs.example", "Design Engineer, Web — Paperplane", 0, 3),
        ("designjobs.example", "Senior Design Technologist — Hearth", 0, 12),
        ("designjobs.example", "Founding Design Engineer — Orbitly", 1, 12),
        ("webflowjobs.example", "Creative Developer — Studio Nord", 0, 19),
        ("webflowjobs.example", "Front-end / Motion — Lumen Agency", 0, 19),
        ("swiftdocs.example", "Foundation Models framework", 0, 0.2),
        ("swiftdocs.example", "Liquid Glass — adopting the new design", 0, 1),
        ("swiftdocs.example", "Observation in Swift 6", 1, 5),
        ("swiftforum.example", "Strict concurrency: a migration story", 0, 10),
        ("swiftforum.example", "Why is my @Observable not updating?", 0, 10),
        ("recipes.example", "Beef and beetroot stew, step by step", 1, 11),
        ("recipes.example", "Ricotta pancakes for a slow Sunday", 1, 11),
        ("recipes.example", "Sourdough rye soup", 1, 33),
        ("recipes.example", "Lentil soup in 30 minutes", 1, 33),
        ("flights.example", "Berlin → Lisbon, 14–21 Mar", 0, 6),
        ("flights.example", "Lisbon → Berlin, cheapest week", 0, 6),
        ("flights.example", "Flight alerts for Lisbon", 1, 14),
        ("stays.example", "Alfama apartment with a terrace", 0, 6),
        ("stays.example", "Hotel near Time Out Market", 1, 6),
        ("citytrains.example", "The new city trains, line by line", 0, 45),
        ("harbourcafe.example", "Harbour Café", 1, 28),
        ("docs.example.org", "Getting started — Example Docs", 0, 0.1),
        ("code.example.net", "tidy-tabs — README", 0, 3),
        ("weather.example.com", "Weather — 7-day forecast", 1, 0.1),
        ("cinema.example", "What's on this week — Riverside Cinema", 1, 21),
        ("northbank.example", "Send money — Northbank online banking", 0, 0.3),
        ("gymclub.example", "Class timetable — Fitness Club", 1, 17),
        ("booksale.example", "Books under $10 — the summer sale", 1, 24),
        ("carservice.example", "Annual car service — book a slot", 0, 31),
        ("musiclist.example", "Jazz Focus — a playlist for work", 1, 2),
        ("bikeshop.example", "Gravel tyres 700×40 compared", 0, 13),
        ("newsletter.example", "Weekly Reading: design engineering", 0, 9),
        ("maps.example.com", "Forest loop by bike — 60 km", 1, 15),
        ("taxes.example.org", "Filing your tax return: a checklist", 0, 58),
        ("coursehub.example", "SwiftUI animation course", 0, 27),
    ]
    // swiftlint:enable line_length
}
