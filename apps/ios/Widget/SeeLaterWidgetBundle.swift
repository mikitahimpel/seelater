import SeeLaterCrashReporting
import SeeLaterDigest
import SwiftUI
import WidgetKit

@main
struct SeeLaterWidgetBundle: WidgetBundle {
    init() {
        CrashReporting.start(.widget)
    }

    var body: some Widget {
        NextToReadWidget()
    }
}
