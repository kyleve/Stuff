@testable import BroadwayCore
import Testing

// MARK: - Test Fixtures

private enum ColorTheme: String, BTheme {
    static let defaultValue: Self = .light

    case light
    case dark
}

private struct TestStylesheet: BStylesheet {
    var color: ColorTheme

    init(context: SlicingContext) {
        color = context.themes[ColorTheme.self]
    }
}

private struct BaseStylesheet: BStylesheet {
    var color: ColorTheme

    init(context: SlicingContext) {
        color = context.themes[ColorTheme.self]
    }
}

private struct DerivedStylesheet: BStylesheet {
    var baseColor: ColorTheme

    init(context: SlicingContext) throws {
        baseColor = try context.stylesheets.get(BaseStylesheet.self).color
    }
}

private struct LeafStylesheet: BStylesheet {
    var baseColor: ColorTheme

    init(context: SlicingContext) throws {
        baseColor = try context.stylesheets.get(DerivedStylesheet.self).baseColor
    }
}

private struct TraitReadingStylesheet: BStylesheet {
    var voiceOver: Bool

    init(context: SlicingContext) {
        voiceOver = context.traits.accessibility.isVoiceOverRunning
    }
}

private struct CycleA: BStylesheet {
    init(context: SlicingContext) throws {
        _ = try context.stylesheets.get(CycleB.self)
    }
}

private struct CycleB: BStylesheet {
    init(context: SlicingContext) throws {
        _ = try context.stylesheets.get(CycleA.self)
    }
}

private struct SelfCycle: BStylesheet {
    init(context: SlicingContext) throws {
        _ = try context.stylesheets.get(SelfCycle.self)
    }
}

private struct CycleC: BStylesheet {
    init(context: SlicingContext) throws {
        _ = try context.stylesheets.get(CycleA.self)
    }
}

private struct ThreeNodeCycleA: BStylesheet {
    init(context: SlicingContext) throws {
        _ = try context.stylesheets.get(ThreeNodeCycleB.self)
    }
}

private struct ThreeNodeCycleB: BStylesheet {
    init(context: SlicingContext) throws {
        _ = try context.stylesheets.get(ThreeNodeCycleC.self)
    }
}

private struct ThreeNodeCycleC: BStylesheet {
    init(context: SlicingContext) throws {
        _ = try context.stylesheets.get(ThreeNodeCycleA.self)
    }
}

private struct FailingSheet: BStylesheet {
    final class Failure: Error {
        let resolver: BStylesheets

        init(resolver: BStylesheets) {
            self.resolver = resolver
        }
    }

    init(context: SlicingContext) throws {
        throw Failure(resolver: context.stylesheets)
    }
}

@MainActor
struct BContextStylesheetTests {
    private func makeContext(
        traits: BTraits = .init(),
        themes: BThemes = .init(),
    ) -> BContext {
        BContext(traits: traits, themes: themes)
    }

    // MARK: - Lazy Creation

    @Test("Accessing a stylesheet creates it lazily from context")
    func lazyCreation() throws {
        var themes = BThemes()
        themes[ColorTheme.self] = .dark

        let context = makeContext(themes: themes)
        let sheet = try context.stylesheets.get(TestStylesheet.self)

        #expect(sheet.color == .dark)
    }

    // MARK: - Invalidation

    @Test("Changing themes produces a stylesheet with the new theme")
    func themeInvalidation() throws {
        var context = makeContext()

        let before = try context.stylesheets.get(TestStylesheet.self)
        #expect(before.color == .light)

        context.themes[ColorTheme.self] = .dark

        let after = try context.stylesheets.get(TestStylesheet.self)
        #expect(after.color == .dark)
    }

    @Test("A stylesheet reads the current traits from its context")
    func readsTraits() throws {
        var context = makeContext()

        let before = try context.stylesheets.get(TraitReadingStylesheet.self)
        #expect(before.voiceOver == false)

        context.baseTraits.accessibility = BAccessibility(isVoiceOverRunning: true)

        let after = try context.stylesheets.get(TraitReadingStylesheet.self)
        #expect(after.voiceOver == true)
    }

    // MARK: - Stylesheet Dependencies

    @Test("A stylesheet can depend on another stylesheet")
    func directDependency() throws {
        var themes = BThemes()
        themes[ColorTheme.self] = .dark

        let context = makeContext(themes: themes)
        let derived = try context.stylesheets.get(DerivedStylesheet.self)

        #expect(derived.baseColor == .dark)
    }

    @Test("Transitive stylesheet dependencies resolve correctly")
    func transitiveDependency() throws {
        var themes = BThemes()
        themes[ColorTheme.self] = .dark

        let context = makeContext(themes: themes)
        let leaf = try context.stylesheets.get(LeafStylesheet.self)

        #expect(leaf.baseColor == .dark)
    }

    @Test("Dependent stylesheet reflects theme changes")
    func dependencyThemeInvalidation() throws {
        var context = makeContext()

        let before = try context.stylesheets.get(DerivedStylesheet.self)
        #expect(before.baseColor == .light)

        context.themes[ColorTheme.self] = .dark

        let after = try context.stylesheets.get(DerivedStylesheet.self)
        #expect(after.baseColor == .dark)
    }

    // MARK: - Cycle Detection

    @Test("Cycles include the repeated type and exclude unrelated ancestors")
    func cyclePaths() {
        let resolver = BContext().stylesheets

        func check(_ type: (some BStylesheet).Type, path: [String]) {
            let error = #expect(throws: StylesheetError.self) {
                _ = try resolver.get(type)
            }
            guard case let .cyclicDependency(actual) = error else {
                Issue.record("Expected a cycle through \(type)")
                return
            }
            #expect(actual == path)
        }

        check(SelfCycle.self, path: ["SelfCycle", "SelfCycle"])
        check(CycleA.self, path: ["CycleA", "CycleB", "CycleA"])
        check(CycleC.self, path: ["CycleA", "CycleB", "CycleA"])
        check(ThreeNodeCycleA.self, path: [
            "ThreeNodeCycleA",
            "ThreeNodeCycleB",
            "ThreeNodeCycleC",
            "ThreeNodeCycleA",
        ])
    }

    @Test("cyclicDependency description shows the full cycle path")
    func cycleDescription() {
        let error = StylesheetError.cyclicDependency(path: ["CycleA", "CycleB", "CycleA"])

        #expect(error.description == "Stylesheet dependency cycle: CycleA → CycleB → CycleA")
    }
}

// MARK: - BContext Tests

@MainActor
struct BContextTests {
    @Test("Default init produces equal instances")
    func defaultEquality() {
        #expect(BContext() == BContext())
    }

    @Test("Contexts with different traits are not equal")
    func traitInequality() {
        var a = BContext()
        a.baseTraits.accessibility = BAccessibility(isVoiceOverRunning: true)
        #expect(a != BContext())
    }

    @Test("Contexts with different themes are not equal")
    func themeInequality() {
        var a = BContext()
        a.themes[ColorTheme.self] = .dark
        #expect(a != BContext())
    }

    @Test("Trait mutation propagates to stylesheets config")
    func traitPropagation() {
        var context = BContext()
        let accessibility = BAccessibility(isVoiceOverRunning: true)
        context.baseTraits.accessibility = accessibility
        #expect(context.traits.accessibility == accessibility)
    }

    @Test("Theme mutation propagates to stylesheets config")
    func themePropagation() throws {
        var context = BContext()
        context.themes[ColorTheme.self] = .dark

        let sheet = try context.stylesheets.get(TestStylesheet.self)
        #expect(sheet.color == .dark)
    }

    @Test("Stylesheets use merged traits when initializer passes non-empty overrides")
    func stylesheetsTraitsMatchMergedAtInit() throws {
        var base = BTraits()
        base.accessibility = BAccessibility(isVoiceOverRunning: false)

        var overrides = BTraits.Overrides()
        overrides.accessibility = BAccessibility(isVoiceOverRunning: true)

        let context = BContext(traits: base, overrides: overrides)

        let sheet = try context.stylesheets.get(TraitReadingStylesheet.self)
        #expect(sheet.voiceOver)
    }
}

// MARK: - Stylesheet Cache Sharing

/// Identity distinguishes independent creations even when they resolve the same inputs.
private final class ObservedSheet: BStylesheet {
    let color: ColorTheme
    let voiceOver: Bool

    init(context: SlicingContext) {
        color = context.themes[ColorTheme.self]
        voiceOver = context.traits.accessibility.isVoiceOverRunning
    }

    static func == (lhs: ObservedSheet, rhs: ObservedSheet) -> Bool {
        lhs.color == rhs.color && lhs.voiceOver == rhs.voiceOver
    }
}

@MainActor
struct BStylesheetCacheSharingTests {
    @Test("Cold copies share one creation and independent contexts have separate caches")
    func sharing() throws {
        let original = BContext()
        let copy = original
        let independent = BContext()

        let first = try original.stylesheets.get(ObservedSheet.self)
        #expect(try original.stylesheets.get(ObservedSheet.self) === first)
        #expect(try copy.stylesheets.get(ObservedSheet.self) === first)
        #expect(original == independent)
        #expect(original.stylesheets == independent.stylesheets)
        #expect(try independent.stylesheets.get(ObservedSheet.self) !== first)
    }

    @Test("Changing traits, overrides or themes selects a key and returning to it reuses the sheet")
    func inputChanges() throws {
        var context = BContext()
        context.themes[ColorTheme.self] = .light
        let initial = context.stylesheets
        let light = try initial.get(ObservedSheet.self)

        context.themes[ColorTheme.self] = .dark
        let dark = try context.stylesheets.get(ObservedSheet.self)
        #expect(dark.color == .dark)
        #expect(try initial.get(ObservedSheet.self) === light)

        context.traitOverrides.accessibility = BAccessibility(isVoiceOverRunning: true)
        let accessible = try context.stylesheets.get(ObservedSheet.self)
        #expect(accessible.voiceOver)

        context.traitOverrides.accessibility = nil
        #expect(try context.stylesheets.get(ObservedSheet.self) === dark)
        context.themes[ColorTheme.self] = .light
        #expect(try context.stylesheets.get(ObservedSheet.self) === light)

        context.baseTraits.accessibility = BAccessibility(isVoiceOverRunning: true)
        context.themes[ColorTheme.self] = .dark
        #expect(try context.stylesheets.get(ObservedSheet.self) === accessible)
    }

    @Test("A resolver retained from a throwing initializer can retry without a stale cycle")
    func retryAfterThrow() throws {
        func attempt(_ resolver: BStylesheets) throws -> FailingSheet.Failure {
            let error = try #require(throws: StylesheetError.self) {
                _ = try resolver.get(FailingSheet.self)
            }
            guard case let .creationFailed(_, underlying) = error else { throw error }
            return try #require(underlying as? FailingSheet.Failure)
        }

        let first = try attempt(BContext().stylesheets)
        let retry = try attempt(first.resolver)
        #expect(retry !== first)
    }
}
