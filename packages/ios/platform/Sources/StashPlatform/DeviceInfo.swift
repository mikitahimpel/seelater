import Foundation

#if os(iOS)
import UIKit
#endif

public enum DeviceInfo {
    @MainActor
    public static var defaultName: String {
        #if os(iOS)
        UIDevice.current.model
        #else
        "Mac"
        #endif
    }
}
