# An optional macro for node identity

Start the [API comparison](01-compare-flow-apis.md) with handwritten Swift. Candidate B gives each screen a typed handle and each transition an explicit edge key. One piece of bookkeeping recurs when a node carries live state. The transition table and Flyover need the same stable node ID regardless of the payload. An optional member macro could generate that projection.

## What a flow author writes

This sketch uses a region count as a sample payload. Each dictionary key names a Swift case. Its value is the wire ID that a versioned fixture can retain across releases.

```swift
@FlowNodeIDs([
    "pick": "onboarding.regions.pick",
    "customize": "onboarding.regions.customize",
])
enum RegionsStep {
    case pick
    case customize(regionCount: Int)
}
```

The exact handwritten equivalent is the same enum with the attribute removed and these two members inside its braces. A client can write them directly and use the same transition table.

```swift
enum NodeID: String, CaseIterable {
    case pick = "onboarding.regions.pick"
    case customize = "onboarding.regions.customize"
}

var nodeID: NodeID {
    switch self {
    case .pick: .pick
    case .customize: .customize
    }
}
```

Both the screen handle and the fixture can refer to `RegionsStep.NodeID.customize`. Renaming the Swift case requires updating its dictionary key and typed references. Keeping the literal preserves its wire identity. Changing the literal calls for a decision about migrating previously recorded fixture witnesses. The transition table still owns sources, edges, guards and destinations. Children and parents still own their inputs, outputs, dependencies and effects. Only an executed fixture supplies a witness.

## Diagnostics and cost

Declare the fixed role `@attached(member, names: named(NodeID), named(nodeID))`. Swift gives the plugin syntax for the annotated declaration and checks the expanded Swift. The macro can match local cases to literal keys. Diagnosing duplicate IDs across independently composed flows belongs at composition. [Swift language guide](https://docs.swift.org/latest/documentation/the-swift-programming-language/macros/) · [SE-0389](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0389-attached-macros.md)

Follow the repository’s host-side macro tests. Compare the expansion above verbatim and check diagnostic locations for a missing or stale case key, a duplicate, empty or interpolated ID, or a collision with either generated name. Compile a consumer fixture and assert that two different payloads yield the same ID. A case-rename fixture should still match the previously recorded literal. Periscope separately tests expansion diagnostics and calls to its generated API. [Expansion tests](../../Shared/Periscope/PeriscopeMacros/Tests/LogScopeMacroTests.swift) · [Compiled consumer tests](../../Shared/Periscope/PeriscopeCore/Tests/LogMacrosTests.swift)

An opt-in macro product would add a host compiler plugin to build and maintain. The repository pins Xcode 27.2 and SwiftSyntax 603.0.2 with a Swift tools 6.2 manifest. Revisit the macro if the comparison finds the same projection in two flows. Compare handwritten and annotated declarations, measure clean and incremental build times on the pinned toolchain, and retain the macro only if the saved repetition justifies that cost. [Xcode pin](../../.xcode-version) · [Package manifest](../../Package.swift) · [Periscope macro conventions](../../Shared/Periscope/PeriscopeMacros/AGENTS.md)
