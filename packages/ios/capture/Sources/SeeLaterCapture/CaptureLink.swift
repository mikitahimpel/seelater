import Foundation
import SeeLaterAPI

enum CaptureLink {
    static let maxTitleLength = 1000

    static func input(url: URL, title: String?, deviceID: DeviceID?) throws(CaptureError)
        -> SaveLinkInput
    {
        guard let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
            url.host() != nil
        else {
            throw .notAWebLink
        }
        return SaveLinkInput(url: url.absoluteString, title: cleanTitle(title), deviceId: deviceID)
    }

    static func cleanTitle(_ title: String?) -> String? {
        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !trimmed.isEmpty else {
            return nil
        }
        return String(trimmed.prefix(maxTitleLength))
    }
}
