import Foundation
import Sentry

/// Nothing the user saved or typed may reach Sentry. Events lose request, user, extras and the
/// device name; breadcrumbs are kept only for a short list of system categories, with only
/// allowed data keys; free text loses URLs, e-mails and tokens.
public enum CrashScrubber {
    static let allowedBreadcrumbCategories: Set<String> = [
        "app.lifecycle", "device.event", "device.orientation", "memory.pressure", "http",
    ]
    static let allowedBreadcrumbDataKeys: Set<String> = [
        "state", "action", "position", "pressure", "footprint_mb", "method", "status_code",
    ]
    static let httpBreadcrumbDataKeys: Set<String> = ["method", "status_code"]
    static let maximumTextLength = 200
    static let urlPlaceholder = "[url]"
    static let emailPlaceholder = "[email]"
    static let tokenPlaceholder = "[token]"

    // Any scheme, so `file:` and custom schemes go too.
    private static let urlPattern = #"[A-Za-z][A-Za-z0-9+.\-]*://\S+"#
    private static let emailPattern = #"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}"#
    private static let bearerPattern = #"(?i)\b(bearer|basic|token)\s+\S+"#
    // 32+ characters of base64/hex/url-safe alphabet: API tokens, session ids, hashes.
    private static let longTokenPattern = #"[A-Za-z0-9_\-+/=]{32,}"#

    public static func redact(_ text: String) -> String {
        var result = text
        result = replace(urlPattern, in: result, with: urlPlaceholder)
        result = replace(emailPattern, in: result, with: emailPlaceholder)
        result = replace(bearerPattern, in: result, with: tokenPlaceholder)
        result = replace(longTokenPattern, in: result, with: tokenPlaceholder)
        if result.count > maximumTextLength {
            result = String(result.prefix(maximumTextLength)) + "…"
        }
        return result
    }

    public static func scrub(_ event: Event) -> Event? {
        event.request = nil
        event.user = nil
        event.extra = nil
        event.serverName = nil
        event.transaction = nil
        event.fingerprint = nil
        if let message = event.message {
            event.message = SentryMessage(formatted: redact(message.formatted))
        }
        event.exceptions?.forEach { exception in
            exception.value = exception.value.map(redact)
        }
        event.breadcrumbs = event.breadcrumbs?.compactMap(scrub)
        return event
    }

    public static func scrub(_ breadcrumb: Breadcrumb) -> Breadcrumb? {
        guard allowedBreadcrumbCategories.contains(breadcrumb.category) else {
            return nil
        }
        let allowedKeys =
            breadcrumb.category == "http" ? httpBreadcrumbDataKeys : allowedBreadcrumbDataKeys
        breadcrumb.message = nil
        for key in (breadcrumb.data ?? [:]).keys where !allowedKeys.contains(key) {
            breadcrumb.setData(value: nil, key: key)
        }
        return breadcrumb
    }

    private static func replace(_ pattern: String, in text: String, with placeholder: String)
        -> String
    {
        text.replacingOccurrences(of: pattern, with: placeholder, options: .regularExpression)
    }
}
