import Testing

@testable import SeeLaterCrashReporting

@Suite struct CrashReportingConfigurationTests {
    private let dsn = "https://key@o0.ingest.example.com/1"

    private func info(dsn: String?) -> [String: Any] {
        var info: [String: Any] = [
            "CFBundleShortVersionString": "1.0.1",
            "CFBundleVersion": "7",
        ]
        if let dsn {
            info[CrashReportingConfiguration.dsnInfoKey] = dsn
        }
        return info
    }

    @Test(arguments: [nil, "", "  ", "$(SENTRY_DSN)", "${SENTRY_DSN}", "not a dsn"])
    func offWithoutUsableDSN(value: String?) {
        let configuration = CrashReportingConfiguration.make(
            info: info(dsn: value), arguments: [], isDebugBuild: false, receiptName: nil)
        #expect(configuration == nil)
    }

    @Test func debugBuildsAreOffUnlessOptedIn() {
        let off = CrashReportingConfiguration.make(
            info: info(dsn: dsn), arguments: [], isDebugBuild: true, receiptName: nil)
        let on = CrashReportingConfiguration.make(
            info: info(dsn: dsn), arguments: ["-sentry"], isDebugBuild: true, receiptName: nil)
        #expect(off == nil)
        #expect(on?.environment == "debug")
    }

    @Test func releaseIsVersionPlusBuild() {
        let configuration = CrashReportingConfiguration.make(
            info: info(dsn: dsn), arguments: [], isDebugBuild: false,
            receiptName: "sandboxReceipt")
        #expect(configuration?.release == "1.0.1+7")
        #expect(configuration?.environment == "testflight")
    }

    @Test func environmentFollowsTheReceipt() {
        #expect(
            CrashReportingConfiguration.environment(isDebugBuild: false, receiptName: "receipt")
                == "production")
        #expect(
            CrashReportingConfiguration.environment(isDebugBuild: false, receiptName: nil)
                == "development")
    }
}
