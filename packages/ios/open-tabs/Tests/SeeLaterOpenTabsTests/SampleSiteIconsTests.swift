import Foundation
import Testing

@testable import SeeLaterOpenTabs

@Suite("SampleSiteIcons")
struct SampleSiteIconsTests {
    @Test func everyDemoHostGetsAnIcon() async {
        let hosts = Set(SampleTabs.all.compactMap { URL(string: $0.url)?.host() })
        for host in hosts {
            let icon = await SampleSiteIcons.loader.icon(forPage: "https://\(host)/page")
            #expect(icon != nil, "\(host)")
        }
    }

    @Test func aHostKeepsItsIconAndSitesDiffer() {
        let first = SampleSiteIcons.png(for: "recipes.example")
        #expect(first == SampleSiteIcons.png(for: "recipes.example"))
        let hosts = Set(SampleTabs.all.compactMap { URL(string: $0.url)?.host() })
        let looks = Set(hosts.compactMap { SampleSiteIcons.png(for: $0) })
        #expect(looks.count >= hosts.count / 2)
    }

    @Test func theDemoTabsReadInEnglish() {
        let nonLatin = SampleTabs.all.filter { entry in
            entry.title.unicodeScalars.contains { (0x0100...0x04FF).contains($0.value) }
        }
        #expect(nonLatin.isEmpty, "\(nonLatin.map(\.title))")
    }
}
