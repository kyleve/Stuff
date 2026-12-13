import PeriscopeCore

@LogScope("CloudSyncStatus")
enum CloudSyncStatusLog {
    @LogEvent(
        "account-check-failed",
        level: .warning,
        message: "Could not check iCloud account status",
    )
    struct AccountCheckFailed {
        @LogField(exposure: .restricted, kind: .errorDetails)
        var error: LogError
    }
}
