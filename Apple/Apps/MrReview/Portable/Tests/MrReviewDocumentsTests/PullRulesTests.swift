import Foundation
import MrReviewAPI
@testable import MrReviewDocuments
import Testing

private let root = ".mrreview/review.toml"
private let snapshots = #"""
[[rules]]
name = "Other snapshots"
path = '(^|/)__Snapshots__/.*\.png$'
criticality = "unimportant"

[[rules]]
name = "Standard pair"
path = '(^|/)__Snapshots__/.*_(iPhone|iPad)(_(phone-compact-regular|tablet-regular-regular))?(_dark)?\.png$'
criticality = "regular"
"""#

private func blob(_ path: String) -> PullBlob {
    PullBlob(path: path, mode: "100644", oid: "example")
}

private func patch(old: String?, new: String?, lines: [PullLine] = []) -> PullPatch {
    let file = PullFile(
        id: "file",
        status: "M",
        old: old.map(blob),
        new: new.map(blob),
        additions: lines.count { $0.kind == .addition },
        deletions: lines.count { $0.kind == .deletion },
    )
    return PullPatch(file: file, lines: lines, issue: nil)
}

private func before(_ line: Int, _ text: String) -> PullLine {
    .init(kind: .deletion, old: line, new: nil, text: text)
}

private func after(_ line: Int, _ text: String) -> PullLine {
    .init(kind: .addition, old: nil, new: line, text: text)
}

private func classify(
    _ patch: PullPatch,
    _ configs: [String: String],
    override: PullCriticality? = nil,
    focus: [PullFocus] = [],
) -> PullClassification {
    PullRules
        .evaluate(patch: patch, focus: focus, override: override) {
            configs[$0].map { Data($0.utf8) }
        }
}

@Test func rulePreviewCountsTheStandardPairAndTwoExceptions() {
    var preview = PullRulePreview()
    for variant in ["", "_dark", "_ax5", "_dark_ax3_contrast"] {
        let patch = patch(old: nil, new: "Where/__Snapshots__/Screen_iPhone\(variant).png")
        let base = classify(patch, [:])
        let proposed = classify(patch, [root: snapshots])
        preview.record(file: patch.file, base: base, proposed: proposed)
        #expect(proposed.warnings.isEmpty)
        #expect(proposed.level == (variant.contains("ax") ? .unimportant : .regular))
    }
    #expect(preview.fileCount == 4)
    #expect(preview.changedFiles == 2)
    #expect(preview.changedLines == 0)
    #expect(preview.matches.count == 2)
    #expect(preview.misses.count == 2)
    #expect(preview.incompleteFiles == 0)
}

@Test func ruleInheritanceUsesDirectoryRelativePathsAndPreservesEveryReason() throws {
    let nested = #"""
    version = 1
    [[ rules ]]
    name = "Contrast #1" # trailing comment
    path = "^__Snapshots__/.*\\.png$"
    reason = "Inspect \u03B1"
    criticality = "critical"
    """#
    let configs = [
        root: snapshots,
        "Where/" + root: nested,
        "Where/Child/" + root: "criticality = 'regular'",
        "Elsewhere/" + root: "bad",
    ]
    let item = patch(old: nil, new: "Where/__Snapshots__/é_iPad_dark_ax3.png")
    let result = classify(item, configs, override: .skim)
    #expect(result.warnings.isEmpty)
    #expect(result.level == .skim)
    #expect(result.file.new.map(\.level) == [.unimportant, .critical])
    #expect(result.file.new.last?.line == 2)
    #expect(result.file.new.last?.reason == "Inspect α")
    #expect(result.file.oldLevel == nil)
    #expect(result.file.newLevel == .critical)
    #expect(result.criticalCount == 1)
    let reset = classify(item, configs)
    #expect(reset.level == .critical)
    let sibling = patch(old: "Other/__Snapshots__/é_iPad_ax3.png", new: nil)
    #expect(classify(sibling, configs).level == .unimportant)
    let child = patch(old: nil, new: "Where/Child/__Snapshots__/é_iPad_ax3.png")
    #expect(classify(child, configs).level == .regular)
    #expect(try JSONDecoder()
        .decode(PullClassification.self, from: JSONEncoder().encode(result)) == result)
}

@Test func ruleReplacementUsesTheMoreVisibleOfEveryPair() {
    let patch = patch(old: "Old/a", new: "New/a", lines: [before(2, "old"), after(8, "new")])
    for left in PullCriticality.allCases {
        for right in PullCriticality.allCases {
            let result = classify(patch, [
                "Old/" + root: "criticality = '\(left.rawValue)'",
                "New/" + root: "criticality = '\(right.rawValue)'",
            ])
            #expect(result.warnings.isEmpty)
            let expected = [PullCriticality.critical, .regular, .skim, .unimportant]
                .first { $0 == left || $0 == right }
            #expect(result.level == expected)
            #expect(result.decision(side: .old, line: 2).presentation == expected)
            #expect(result.decision(side: .new, line: 8).presentation == expected)
            #expect(result.foldedCount == (expected == .unimportant ? 2 : 0))
        }
    }
}

@Test func ruleMixedLockfileKeepsFocusAndBothSidesOfACriticalVersion() {
    let settings = #"""
    [[rules]]
    name = "Hashes"
    path = '^Package\.resolved$'
    content = '^\s*"(originHash|revision)"\s*:\s*"[0-9a-f]{40,64}",?$'
    criticality = "unimportant"
    [[rules]]
    name = "Pre-1.0"
    content = '^\s*"version"\s*:\s*"0\.'
    criticality = "critical"
    """#
    let old = String(repeating: "a", count: 40)
    let new = String(repeating: "b", count: 64)
    let gap = PullLine(kind: .header, old: nil, new: nil, text: "@@")
    let lines = [
        before(2, " \"originHash\":\"\(old)\","),
        after(2, " \"originHash\":\"\(new)\","),
        gap,
        before(9, " \"revision\":\"\(old)\""),
        before(10, " \"version\":\"0.9\""),
        after(9, " \"revision\":\"\(new)\""),
        after(10, " \"version\":\"1.0\""),
        gap,
        before(81, " \"revision\":\"\(old)\""),
        before(82, " \"version\":\"1.1\""),
        after(81, " \"revision\":\"\(new)\""),
        after(82, " \"version\":\"1.2\""),
    ]
    let patch = patch(old: "Package.resolved", new: "Package.resolved", lines: lines)
    let base = classify(patch, [:])
    let result = classify(patch, [root: settings])
    #expect(result.warnings.isEmpty)
    #expect(result.level == .critical)
    #expect(result.changedCount == 10)
    #expect(result.foldedCount == 6)
    #expect(result.criticalCount == 2)
    #expect(result.decision(side: .new, line: 10).newLevel == .regular)
    #expect(result.decision(side: .new, line: 10).presentation == .critical)
    #expect(result.decision(side: .old, line: 82).presentation == .regular)
    #expect(result.introducesCritical(comparedTo: base))
    let focus = PullFocus(reason: "Check", fileID: "file", side: .old, lines: 9 ... 9, issue: nil)
    let focused = classify(patch, [root: settings], focus: [focus, focus])
    #expect(focused.foldedCount == 4)
    #expect(focused.decision(side: .new, line: 9).level == .unimportant)
    #expect(focused.decision(side: .new, line: 9).presentation == .regular)
    let local = classify(patch, [root: settings], override: .skim)
    #expect(local.level == .skim)
    #expect(local.criticalCount == 2)
    var preview = PullRulePreview()
    preview.record(file: patch.file, base: base, proposed: result)
    #expect(preview.changedLines == 8)
}

@Test func ruleIntervalsDetectNewCriticalCoordinatesEvenWhenTheCountIsUnchanged() {
    let patch = patch(
        old: nil,
        new: "a",
        lines: [after(1, "x"), after(2, "x"), after(3, "y"), after(4, "y")],
    )
    func matching(_ value: String) -> PullClassification {
        classify(
            patch,
            [root: "[[rules]]\nname='match'\ncriticality='critical'\ncontent='\(value)'"],
            override: .unimportant,
        )
    }
    let old = matching("x")
    let new = matching("y")
    #expect(old.ranges.map(\.lines) == [1 ... 2, 3 ... 4])
    #expect(old.criticalCount == new.criticalCount)
    #expect(new.introducesCritical(comparedTo: old))
    #expect(!old.introducesCritical(comparedTo: old))
}

@Test func ruleAmbiguousRunsAndRenamedSettingsStayVisible() {
    let fold = [root: "criticality = 'unimportant'"]
    let repeated = patch(
        old: "a",
        new: "a",
        lines: [before(1, "same"), before(2, "same"), after(1, "one"), after(2, "two")],
    )
    let unequal = patch(
        old: "a",
        new: "a",
        lines: [before(1, "first"), after(1, "one"), after(2, "two")],
    )
    let settings = patch(
        old: "Nested/" + root,
        new: "ordinary",
        lines: [before(1, "one"), after(1, "two")],
    )
    for patch in [repeated, unequal, settings] {
        let result = classify(patch, fold, override: .unimportant)
        #expect(result.level == .regular)
        #expect(result.foldedCount == 0)
        #expect(result.ranges.allSatisfy { $0.decision.reveal != nil })
    }
    #expect(PullRules.isSettings(settings.file))
    #expect(classify(repeated, [root: "criticality = 'critical'"]).criticalCount == 4)
}

@Test func ruleFailuresExposeTheEntireFileEvenUnderAnOverride() {
    let patch = patch(old: nil, new: "A/File", lines: [after(1, "hello")])
    let rule = "[[rules]]\nname='a'\ncriticality='skim'\n"
    for bad in [
        "version = 2",
        "version = 01",
        "criticality = 'low'",
        "include='foo'",
        "criticality='skim' junk",
        "criticality='skim'\ncriticality='critical'",
        rule,
        rule + "path='a'\n" + rule + "content='b'",
        rule + "path='('",
        rule + "path='(?=a)'",
        rule + "path='(a)\\1'",
        rule + "path='[z-a]'",
        rule + "path='x{10,2}'",
        rule + "path='((a{1024}){1024})'",
        rule + "content='x' # ok\nbogus='x'",
        rule + "path='\(String(repeating: "x", count: 1025))'",
        "#" + String(
            repeating: "x",
            count: 65536,
        ),
    ] {
        let result = classify(
            patch,
            [root: "criticality='unimportant'", "A/" + root: bad],
            override: .unimportant,
        )
        #expect(result.level == .regular)
        #expect(result.foldedCount == 0)
        #expect(result.warnings.first?.contains("A/" + root) == true)
        #expect(result.file.override == nil)
    }
    let failed = PullRules
        .evaluate(patch: patch, focus: [], override: .unimportant) { _ in
            throw CocoaError(.fileReadNoPermission)
        }
    var preview = PullRulePreview()
    preview.record(file: patch.file, base: classify(patch, [:]), proposed: failed)
    #expect(preview.incompleteFiles == 1)
    #expect(preview.misses.isEmpty)
    #expect(preview.unavailable.first?.warnings.isEmpty == false)
}

@Test func rulePathValidationAndRawSpelling() {
    for path in [root, "Where/" + root, "é/" + root] {
        #expect(PullRules.isConfigurationPath(path))
    }
    for path in [
        "/" + root,
        "../" + root,
        "a/./" + root,
        "a//" + root,
        root + "/other",
        "review.toml",
        "a\u{0}/" + root,
    ] {
        #expect(!PullRules.isConfigurationPath(path))
    }
    let patch = patch(old: "é/a", new: "e\u{301}/a")
    let result = PullRules.evaluate(patch: patch, focus: [], override: nil) { path in
        path.utf8.elementsEqual(("é/" + root).utf8) ? Data("criticality='critical'".utf8) : nil
    }
    #expect(result.file.oldLevel == .critical)
    #expect(result.file.newLevel == .regular)
}

@Test func ruleAutomatonHandlesNestedEmptyLoopsAndAnchorsWithoutBacktracking() throws {
    let budget = RuleBudget()
    let pattern = try RulePattern("^((a?|aa)*)+b$", budget: budget)
    #expect(try !pattern.matches(String(repeating: "a", count: 5000), budget: budget))
    #expect(try pattern.matches("aaaaab", budget: budget))
    #expect(try !pattern.matches("baab", budget: budget))
    let suffix = try RulePattern(#"[^0-9]é\d{2,}$"#, budget: budget)
    #expect(try suffix.matches("abcé123", budget: budget))
    #expect(try !suffix.matches("3é12", budget: budget))
}

@Test func ruleCandidateValidationCatchesUnsupportedAndExcessiveInputsBeforeMatching() throws {
    try PullRules.validateConfiguration(path: root, data: Data("version = 1\r\n".utf8))
    #expect(throws: RuleFailure.self) { try PullRules.validateConfiguration(
        path: "../" + root,
        data: Data(),
    ) }
    #expect(throws: RuleFailure.self) { try PullRules.validateConfiguration(
        path: root,
        data: Data([0xFF]),
    ) }
    let tooMany = (0 ... 256).map { "[[rules]]\nname='\($0)'\npath='.'\ncriticality='skim'" }
        .joined(separator: "\n")
    #expect(throws: RuleFailure.self) { try PullRules.validateConfiguration(
        path: root,
        data: Data(tooMany.utf8),
    ) }
    let budget = RuleBudget()
    #expect(throws: RuleFailure.self) { try budget.spend(8_000_001) }
}

@Test func ruleMissingBytesAndConfusableGitPathsCannotFold() {
    let blob = PullBlob(path: "display", mode: "100644", oid: "a", rawPath: Data([0xFF]))
    let file = PullFile(id: "f", status: "A", old: nil, new: blob, additions: 0, deletions: 0)
    for item in [
        PullPatch(file: file, lines: [], issue: nil),
        PullPatch(file: file, lines: [], issue: "Missing source"),
        PullPatch(
            file: patch(old: nil, new: "a", lines: [after(1, "hello")]).file,
            lines: [],
            issue: nil,
        ),
    ] {
        let result = classify(item, [:], override: .unimportant)
        #expect(!result.warnings.isEmpty)
        #expect(result.level == .regular)
    }
}

@Test func ruleDeletionMatchesSourceIndentationAndSkipsUnchangedContext() {
    let context = PullLine(kind: .context, old: 1, new: 1, text: "    value")
    let patch = patch(
        old: "old",
        new: "new",
        lines: [context, before(2, "    value"), before(3, "value")],
    )
    let config = "[[rules]]\nname='Indentation'\ncontent='^    value$'\ncriticality='unimportant'"
    let result = classify(patch, [root: config])
    #expect(result.changedCount == 2)
    #expect(result.foldedCount == 1)
    #expect(result.decision(side: .old, line: 1).presentation == .regular)
    #expect(result.decision(side: .old, line: 2).presentation == .unimportant)
    #expect(result.decision(side: .old, line: 3).presentation == .regular)
}
