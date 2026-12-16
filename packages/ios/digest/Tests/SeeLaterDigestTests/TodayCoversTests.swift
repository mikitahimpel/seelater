import Foundation
import SeeLaterAPI
import Testing

@testable import SeeLaterDigest

@Suite("TodayCovers")
struct TodayCoversTests {
    static func pick(_ id: String, image: String?) -> TodayPick {
        TodayPick(
            id: LinkID(id),
            url: "https://example.com/\(id)",
            title: "Title \(id)",
            summary: nil,
            site: "example.com",
            type: .article,
            isNew: true,
            imageURL: image,
            savedAt: Date(timeIntervalSince1970: 0)
        )
    }

    static func temporaryDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func savesThePicturesOfPicksThatHaveOne() async {
        let covers = TodayCovers(directory: Self.temporaryDirectory())
        let picks = [
            Self.pick("a", image: "https://example.com/a.jpg"),
            Self.pick("b", image: nil),
        ]
        await covers.refresh(for: picks) { _ in Data([1, 2, 3]) }
        #expect(covers.file(for: LinkID("a")) != nil)
        #expect(covers.file(for: LinkID("b")) == nil)
    }

    @Test func aPictureThatFailsLeavesNoFile() async {
        let covers = TodayCovers(directory: Self.temporaryDirectory())
        await covers.refresh(for: [Self.pick("a", image: "https://example.com/a.jpg")]) { _ in
            nil
        }
        #expect(covers.file(for: LinkID("a")) == nil)
    }

    @Test func dropsThePicturesOfLinksNoLongerPicked() async {
        let covers = TodayCovers(directory: Self.temporaryDirectory())
        let first = [
            Self.pick("a", image: "https://example.com/a.jpg"),
            Self.pick("b", image: "https://example.com/b.jpg"),
        ]
        await covers.refresh(for: first) { _ in Data([1]) }
        await covers.refresh(for: [first[1]]) { _ in Data([1]) }
        #expect(covers.file(for: LinkID("a")) == nil)
        #expect(covers.file(for: LinkID("b")) != nil)
    }

    @Test func clearRemovesEveryPicture() async {
        let covers = TodayCovers(directory: Self.temporaryDirectory())
        await covers.refresh(for: [Self.pick("a", image: "https://example.com/a.jpg")]) { _ in
            Data([1])
        }
        covers.clear()
        #expect(covers.file(for: LinkID("a")) == nil)
    }
}
