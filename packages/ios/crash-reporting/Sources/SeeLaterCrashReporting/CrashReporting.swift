import Dispatch
import Foundation
import Sentry

public enum CrashReporting {
    /// Hangs shorter than this are normal on a phone; it is Sentry's own default.
    static let appHangTimeout: TimeInterval = 2
    static let bytesPerMegabyte = 1_048_576

    private static let memoryPressure = MemoryPressureWatcher()

    /// Call first thing in the process. Does nothing without a DSN (see
    /// `CrashReportingConfiguration.make`), and a second call does nothing.
    public static func start(_ target: CrashReportingTarget) {
        guard SentrySDK.isEnabled == false else {
            return
        }
        guard let configuration = currentConfiguration() else {
            return
        }
        SentrySDK.start { options in
            apply(configuration, to: options)
        }
        SentrySDK.configureScope { scope in
            scope.setTag(value: target.rawValue, key: "target")
        }
        memoryPressure.start()
    }

    static func currentConfiguration() -> CrashReportingConfiguration? {
        #if DEBUG
        let isDebugBuild = true
        #else
        let isDebugBuild = false
        #endif
        return CrashReportingConfiguration.make(
            info: Bundle.main.infoDictionary ?? [:],
            arguments: ProcessInfo.processInfo.arguments,
            isDebugBuild: isDebugBuild,
            receiptName: Bundle.main.appStoreReceiptURL?.lastPathComponent
        )
    }

    static func apply(_ configuration: CrashReportingConfiguration, to options: Options) {
        options.dsn = configuration.dsn
        options.releaseName = configuration.release
        options.dist = configuration.build
        options.environment = configuration.environment

        options.enableCrashHandler = true
        options.enableWatchdogTerminationTracking = true
        options.enableAppHangTracking = true
        options.appHangTimeoutInterval = appHangTimeout
        options.enableAutoBreadcrumbTracking = true
        options.enableNetworkBreadcrumbs = true

        options.sendDefaultPii = false
        options.tracesSampleRate = 0
        options.enableNetworkTracking = false
        options.enableCaptureFailedRequests = false
        options.enableLogs = false
        options.enableMetrics = false
        // Not on the macOS host the unit tests run on.
        #if os(iOS)
        options.attachScreenshot = false
        options.attachViewHierarchy = false
        options.enableUserInteractionTracing = false
        options.sessionReplay.sessionSampleRate = 0
        options.sessionReplay.onErrorSampleRate = 0
        #endif

        options.beforeSend = { event in CrashScrubber.scrub(event) }
        options.beforeBreadcrumb = { breadcrumb in CrashScrubber.scrub(breadcrumb) }
    }
}

/// Leaves a breadcrumb when the system reports memory pressure, with the app's footprint, so a
/// memory kill that follows shows how it got there.
final class MemoryPressureWatcher: @unchecked Sendable {
    private var source: DispatchSourceMemoryPressure?

    func start() {
        guard source == nil else {
            return
        }
        let source = DispatchSource.makeMemoryPressureSource(
            eventMask: [.warning, .critical],
            queue: .global(qos: .utility)
        )
        source.setEventHandler { [weak source] in
            guard let source else {
                return
            }
            let crumb = Breadcrumb(level: .warning, category: "memory.pressure")
            crumb.setData(
                value: source.data.contains(.critical) ? "critical" : "warning", key: "pressure")
            crumb.setData(value: Self.footprintMegabytes(), key: "footprint_mb")
            SentrySDK.addBreadcrumb(crumb)
        }
        source.resume()
        self.source = source
    }

    static func footprintMegabytes() -> Int {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size
        )
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            return 0
        }
        return Int(info.phys_footprint) / CrashReporting.bytesPerMegabyte
    }
}
