import Foundation
#if os(iOS)
import UIKit
#endif

/// The app's own page in the Settings app, where the person turns notifications back on.
public enum SystemSettings {
    public static var appURL: URL? {
        #if os(iOS)
        URL(string: UIApplication.openSettingsURLString)
        #else
        nil
        #endif
    }
}
