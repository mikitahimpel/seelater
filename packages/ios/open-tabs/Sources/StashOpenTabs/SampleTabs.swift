import Foundation
import StashPlatform

/// The demo's 66 invented tabs, in Russian, Polish and English, on invented `.example` sites that
/// group by topic (parcels, a shop's order, jobs, a renovation) and by site, some left untouched
/// for weeks.
public enum SampleTabs {
    struct Entry {
        let url: String
        let title: String
        /// 0 is the laptop, 1 the iPhone.
        let device: Int
        let ageDays: Double
    }

    /// The topic a stand-in model gives each site, so previews and UI tests show the groups as the
    /// on-device model would name them.
    public static let topics: [String: String] = [
        "cosstore.example": "COS order",
        "dpdtrack.example": "Parcel tracking",
        "inpostparcel.example": "Parcel tracking",
        "cdekpost.example": "Parcel tracking",
        "leroy.example": "Home renovation",
        "ikeahome.example": "Home renovation",
        "obiparts.example": "Home renovation",
        "capitalcareers.example": "Fintech jobs",
        "fintechjobs.example": "Fintech jobs",
        "designjobs.example": "Design engineer jobs",
        "webflowjobs.example": "Design engineer jobs",
        "swiftdocs.example": "Learning SwiftUI",
        "swiftforum.example": "Learning SwiftUI",
        "recipes.example": "Рецепты",
        "flights.example": "Trip to Lisbon",
        "stays.example": "Trip to Lisbon",
    ]

    /// A model that names tabs from `topics` by their site and leaves the rest out, as the real
    /// one does when a tab fits no topic.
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
        ("cosstore.example", "COS order #48213 — status", 0, 1),
        ("cosstore.example", "Linen shirt — COS", 0, 3),
        ("cosstore.example", "Women's knitwear — COS", 0, 9),
        ("cosstore.example", "Returns and exchanges — COS", 1, 2),
        ("cosstore.example", "Your bag (3) — COS", 1, 2),
        ("dpdtrack.example", "DPD Polska — śledzenie przesyłki", 0, 0.5),
        ("dpdtrack.example", "Отслеживание посылки 0158…", 1, 1),
        ("dpdtrack.example", "DPD — zmiana terminu doręczenia", 0, 20),
        ("inpostparcel.example", "Paczka InPost — gdzie jest moja paczka?", 1, 1),
        ("inpostparcel.example", "Paczkomat Warszawa Mokotów 04", 1, 18),
        ("cdekpost.example", "СДЭК — отслеживание заказа", 0, 25),
        ("leroy.example", "Farba do ścian biała 10 l — Leroy Merlin", 0, 4),
        ("leroy.example", "Płytki łazienkowe 60×60 — Leroy Merlin", 0, 6),
        ("leroy.example", "Baterie umywalkowe — Leroy Merlin", 0, 6),
        ("leroy.example", "Panele podłogowe dąb — Leroy Merlin", 1, 16),
        ("leroy.example", "Wiertarko-wkrętarka 18 V — Leroy Merlin", 0, 30),
        ("ikeahome.example", "Kuchnia METOD — planer", 0, 8),
        ("ikeahome.example", "Szafka łazienkowa GODMORGON", 1, 8),
        ("obiparts.example", "Listwy przypodłogowe — poradnik", 0, 22),
        ("obiparts.example", "Jak położyć płytki: krok po kroku", 0, 22),
        ("capitalcareers.example", "Senior Product Engineer — Capital.com careers", 0, 2),
        ("capitalcareers.example", "Frontend Engineer, Trading — Capital.com", 0, 2),
        ("capitalcareers.example", "Design Engineer — Capital.com", 1, 5),
        ("capitalcareers.example", "Life at Capital.com", 0, 40),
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
        ("recipes.example", "Борщ с говядиной — пошаговый рецепт", 1, 11),
        ("recipes.example", "Сырники из творога", 1, 11),
        ("recipes.example", "Żurek na zakwasie", 1, 33),
        ("recipes.example", "Lentil soup in 30 minutes", 1, 33),
        ("flights.example", "Warszawa → Lisbon, 14–21 Mar", 0, 6),
        ("flights.example", "Lisbon → Warszawa, cheapest week", 0, 6),
        ("flights.example", "Flight alerts for Lisbon", 1, 14),
        ("stays.example", "Alfama apartment with a terrace", 0, 6),
        ("stays.example", "Hotel near Time Out Market", 1, 6),
        ("citytrains.example", "The new city trains, line by line", 0, 45),
        ("harbourcafe.example", "Harbour Café", 1, 28),
        ("exampledocs.example", "Getting started — Example Docs", 0, 0.1),
        ("tidytabs.example", "tidy-tabs on Example Code", 0, 3),
        ("weatherpl.example", "Pogoda Warszawa — 7 dni", 1, 0.1),
        ("kinoteatr.example", "Репертуар кинотеатра на неделю", 1, 21),
        ("bankpl.example", "Przelew na rachunek — panel klienta", 0, 0.3),
        ("gymclub.example", "Grafik zajęć — Klub Fitness", 1, 17),
        ("booksale.example", "Książki do 20 zł — wyprzedaż", 1, 24),
        ("carservice.example", "Przegląd techniczny — umów termin", 0, 31),
        ("musiclist.example", "Плейлист для работы — Jazz Focus", 1, 2),
        ("bikeshop.example", "Opony gravel 700×40 — porównanie", 0, 13),
        ("newsletter.example", "Weekly Reading: design engineering", 0, 9),
        ("mapsroute.example", "Trasa rowerowa Kampinos — 60 km", 1, 15),
        ("taxform.example", "PIT-37 — jak wypełnić", 0, 58),
        ("coursehub.example", "Курс по SwiftUI анимациям", 0, 27),
    ]
    // swiftlint:enable line_length
}
