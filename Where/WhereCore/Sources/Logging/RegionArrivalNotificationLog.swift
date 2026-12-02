import PeriscopeCore

@LogScope("RegionArrivalNotification")
enum RegionArrivalNotificationLog {
    @LogEvent(
        "submission-failed",
        level: .error,
        message: "Could not submit the arrival notification",
    )
    struct SubmissionFailed {}
}
