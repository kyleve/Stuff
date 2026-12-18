import Foundation

// The Catalyst app loads this plug-in dynamically. A successful link cannot
// tell us whether the shipped bundle can load Sparkle or answer the host.
let app = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let location = app.appending(path: "Contents/PlugIns/MrReviewUpdates.bundle")
guard let plugin = Bundle(url: location),
      plugin.url(forResource: "attribution", withExtension: "json") != nil
else { fatalError("Missing Mr Review Mac plug-in or credits") }
try plugin.loadAndReturnError()
let change = NSSelectorFromString("setDockIcon:dark:")
guard let type = plugin.principalClass as? NSObject.Type,
      type.instancesRespond(to: NSSelectorFromString("observeAvailability:")),
      type.instancesRespond(to: NSSelectorFromString("checkForUpdates")),
      type.instancesRespond(to: change)
else { fatalError("The Mac plug-in does not implement the update and Dock icon commands") }

// Loading the Dock integration without a Sparkle feed must work on local
// builds. A partial pair of images must fail before asking for a Dock tile
// on a headless CI worker.
let instance = type.init()
let result = instance.perform(change, with: nil, with: location)
guard let applied = result?.takeUnretainedValue() as? NSNumber, !applied.boolValue
else { fatalError("Mac plug-in accepted an incomplete Dock icon") }
