import Foundation

public enum NetworkDelay {
    public static let argument = "slowNetwork"

    public static func wait() async {
        #if DEBUG
        let seconds = UserDefaults.standard.double(forKey: argument)
        guard seconds > 0 else {
            return
        }
        try? await Task.sleep(for: .seconds(seconds))
        #endif
    }
}
