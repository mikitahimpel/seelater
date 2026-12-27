import Foundation

/// What `CrashReporting.start` needs. `make` returns nil, and Sentry stays off, whenever there is
/// no usable DSN or the build is a debug build without the opt-in argument.
public struct CrashReportingConfiguration: Equatable, Sendable {
    public static let dsnInfoKey = "SeeLaterSentryDSN"
    public static let debugOptInArgument = "-sentry"

    public let dsn: String
    public let environment: String
    public let release: String
    public let build: String

    public static func make(
        info: [String: Any],
        arguments: [String],
        isDebugBuild: Bool,
        receiptName: String?
    ) -> CrashReportingConfiguration? {
        guard let dsn = usableDSN(info[dsnInfoKey] as? String) else {
            return nil
        }
        if isDebugBuild && !arguments.contains(debugOptInArgument) {
            return nil
        }
        let version = info["CFBundleShortVersionString"] as? String ?? "0"
        let build = info["CFBundleVersion"] as? String ?? "0"
        return CrashReportingConfiguration(
            dsn: dsn,
            environment: environment(isDebugBuild: isDebugBuild, receiptName: receiptName),
            release: "\(version)+\(build)",
            build: build
        )
    }

    /// An unset build setting reaches Info.plist as an empty string or as the unexpanded
    /// `$(SENTRY_DSN)` / `${SENTRY_DSN}`; both mean "no DSN".
    static func usableDSN(_ value: String?) -> String? {
        let trimmed = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let isUnexpanded = trimmed.hasPrefix("$(") || trimmed.hasPrefix("${")
        guard !trimmed.isEmpty, !isUnexpanded, URL(string: trimmed)?.host != nil else {
            return nil
        }
        return trimmed
    }

    static func environment(isDebugBuild: Bool, receiptName: String?) -> String {
        if isDebugBuild {
            return "debug"
        }
        switch receiptName {
        case "sandboxReceipt": return "testflight"
        case nil: return "development"
        default: return "production"
        }
    }
}
