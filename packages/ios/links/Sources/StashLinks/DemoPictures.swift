import Foundation

enum DemoPictures {
    static func url(_ name: String) -> String? {
        #if DEBUG
        Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "DemoPictures")?
            .absoluteString
        #else
        nil
        #endif
    }
}
