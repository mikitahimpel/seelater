import WidgetKit

/// The app's widgets draw from files in the App Group; after writing new ones the app asks
/// WidgetKit to draw them again.
public enum WidgetTimelines {
    public static func reloadAll() {
        WidgetCenter.shared.reloadAllTimelines()
    }
}
