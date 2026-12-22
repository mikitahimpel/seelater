import Foundation
import Testing
@testable import SeeLaterAPI

struct ResponseCacheTests {
    struct Note: Codable, Sendable, Equatable {
        let text: String
        let at: Date
    }

    static func temporaryCache() -> ResponseCache {
        let directory = URL.temporaryDirectory.appending(path: "cache-\(UUID().uuidString)")
        return ResponseCache(directory: directory)
    }

    static func waitForValue(in cache: ResponseCache, named name: String) async -> Note? {
        for _ in 0..<100 {
            if let note = cache.load(Note.self, named: name) {
                return note
            }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return nil
    }

    @Test func aSavedValueComesBackWithItsDate() async {
        let cache = Self.temporaryCache()
        let note = Note(text: "hello", at: Date(timeIntervalSince1970: 1_750_000_000.25))
        cache.save(note, named: "note")

        let loaded = await Self.waitForValue(in: cache, named: "note")

        #expect(loaded == note)
    }

    @Test func aMissingValueIsNil() {
        #expect(Self.temporaryCache().load(Note.self, named: "absent") == nil)
    }

    @Test func noCacheSavesNothingAndLoadsNothing() {
        ResponseCache.none.save(Note(text: "x", at: Date()), named: "note")

        #expect(ResponseCache.none.load(Note.self, named: "note") == nil)
    }
}
