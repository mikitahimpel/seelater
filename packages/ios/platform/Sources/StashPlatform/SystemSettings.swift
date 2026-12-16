import Foundation
#if os(iOS)
import UIKit
#endif

public enum SystemSettings {
    public static var appURL: URL? {
        #if os(iOS)
        URL(string: UIApplication.openSettingsURLString)
        #else
        nil
        #endif
    }
}
