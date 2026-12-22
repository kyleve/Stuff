import PeriscopeCore

@LogScope("WidgetRefresher")
enum WidgetTimelineRefresherLog {
    @LogEvent("wrote-snapshot", message: "Wrote widget snapshot to App Group; reloading timelines")
    struct WroteSnapshot {}

    @LogEvent("recheck-failed", level: .warning)
    struct RecheckFailed {
        @LogField(exposure: .restricted, kind: .errorDetails)
        var error: LogError
        var message: String {
            "Could not verify the published widget snapshot: \(error.description)"
        }
    }

    @LogEvent("publish-failed", level: .error, version: 2)
    struct PublishFailed {
        @LogField(exposure: .restricted, kind: .errorDetails)
        var error: LogError
        var message: String {
            "Failed to publish widget snapshot: \(error.description)"
        }
    }
}
