import Darwin
import MrReviewServiceCore

@main
struct Main {
    static func main() async {
        await exit(HostCommand.run(arguments: Array(CommandLine.arguments.dropFirst())))
    }
}
