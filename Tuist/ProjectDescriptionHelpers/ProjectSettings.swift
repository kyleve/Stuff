import ProjectDescription

public let destinations: Destinations = [.iPhone, .iPad]
public let deployment: DeploymentTargets = .iOS("27.1")
public let projectOptions: Project.Options = .options(
    defaultKnownRegions: ["en"],
    developmentRegion: "en",
)

extension Configuration {
    public static let development = Configuration.debug(name: "Debug")
    public static let beta = Configuration.release(name: "Beta")
    public static let appStore = Configuration.release(name: "Release")
}

public let projectSettings: Settings = {
    // Xcode runs build scripts from either project. Both live one level below the checkout.
    var settings: SettingsDictionary = [
        "STUFF_ROOT": "$(PROJECT_DIR)/..",
        "STRING_CATALOG_GENERATE_SYMBOLS": "YES",
    ]
    let team = Environment.developmentTeam.getString(default: "")
    if !team.isEmpty {
        settings["DEVELOPMENT_TEAM"] = .string(team)
    }
    return .settings(
        base: settings,
        configurations: [.development, .beta, .appStore],
        defaultConfiguration: Configuration.development.name.rawValue,
    )
}()
