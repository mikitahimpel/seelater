import Foundation

/// The photos bundled for the demo launch's sample links, so the screens show real covers without
/// a network. Credits are in `Resources/DemoPictures/CREDITS.md`.
enum DemoPictures {
    /// The file URL of a picture by name, as a link's `imageUrl`.
    static func url(_ name: String) -> String? {
        Bundle.module.url(forResource: name, withExtension: "jpg", subdirectory: "DemoPictures")?
            .absoluteString
    }
}
