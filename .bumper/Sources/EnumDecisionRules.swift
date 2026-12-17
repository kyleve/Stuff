import BumperBowlingCore
import SwiftSyntax

let booleanCaseFallbackRule = Rules.files(
    "swift.boolean_case_fallback",
    severity: .error,
    summary: "Boolean decisions about enum cases use exhaustive switches.",
    scope: RuleScope { $0.path.rawValue.contains("/Sources/") },
) { file in
    let branches = SyntaxQuery<IfExprSyntax>()
        .compactMap { booleanCase(in: $0.node.conditions, body: $0.node.body) }
        .matches(in: file)
    let guards = SyntaxQuery<GuardStmtSyntax>()
        .compactMap { booleanCase(in: $0.node.conditions, body: $0.node.body) }
        .matches(in: file)
    return (branches + guards).map { match in
        match.failure(
            message: "Use an exhaustive switch for enum decisions or equality for a non-enum constant.",
            evidence: ViolationEvidence(
                observed: match.node.trimmedDescription,
                expectation: "name every case, including nested cases that determine the result",
            ),
        )
    }
}

private func booleanCase(
    in conditions: ConditionElementListSyntax,
    body: CodeBlockSyntax,
) -> MatchingPatternConditionSyntax? {
    guard conditions.count == 1,
          let condition = conditions.first?.condition.as(MatchingPatternConditionSyntax.self),
          let pattern = condition.pattern.as(ExpressionPatternSyntax.self)?.expression,
          body.statements.count == 1, let item = body.statements.first?.item,
          item.is(BooleanLiteralExprSyntax.self)
          || item.as(ReturnStmtSyntax.self)?.expression?.is(BooleanLiteralExprSyntax.self) == true
    else { return nil }

    // A nested decision such as .failed(.unavailable) parses as a call.
    // Binding a payload can instead be handling one particular event.
    let member = pattern.as(FunctionCallExprSyntax.self)?.calledExpression ?? pattern
    guard let access = member.as(MemberAccessExprSyntax.self), access.base == nil,
          !pattern.tokens(viewMode: .sourceAccurate).contains(where: {
              $0.tokenKind == .keyword(.let) || $0.tokenKind == .keyword(.var)
          })
    else { return nil }
    return condition
}
