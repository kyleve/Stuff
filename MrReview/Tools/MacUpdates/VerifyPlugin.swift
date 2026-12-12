import Foundation

// The Catalyst app loads this plug-in dynamically. A successful link cannot
// tell us whether the shipped bundle can load Sparkle or answer the host.
let app = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let location = app.appending(path: "Contents/PlugIns/MrReviewUpdates.bundle")
guard let plugin = Bundle(url: location),
      plugin.url(forResource: "attribution", withExtension: "json") != nil
else { fatalError("Missing Mr Review Mac plug-in or credits") }
try plugin.loadAndReturnError()
guard let type = plugin.principalClass as? NSObject.Type,
      type.instancesRespond(to: NSSelectorFromString("observeAvailability:")),
      type.instancesRespond(to: NSSelectorFromString("checkForUpdates"))
else { fatalError("The Mac plug-in does not implement the updater commands") }
