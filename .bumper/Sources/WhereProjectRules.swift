import BumperBowlingCore
import SwiftSyntax

let whereProjectRules = RuleSet {
    whereServicesCompositionOwnershipRule
    Rules.constructionOwnership(
        "CoreLocationSource",
        allowed: RuleScope
            .files(["Apple/Apps/Where/WhereUI/Sources/Launch/InstallationLocation.swift"])
            .union(nonWhereProductionScope),
        id: "where.live_location_source_ownership",
    )
    Rules.singleNominalSpelling(
        suffix: "Log",
        owner: whereLoggingScope.union(nonWhereProductionScope),
        id: "where.logging_type_ownership",
    )
    Rules.constructionOwnership(
        "CloudKitDataCompatibilityTransport",
        allowed: RuleScope.files(["Apple/Apps/Where/Where/Sources/RegularApplicationRuntime.swift"])
            .union(nonWhereProductionScope),
        id: "where.compatibility_transport_ownership",
    )
    reservedRegionLayoutOwnershipRule
    productionStoreOpeningRule
    checkedConcurrencyBoundaryRule
    gregorianCalendarRule
    storeTransactionBoundaryRule
    appShortcutsProviderOwnershipRule
    loggingFacadeRule
    previewCoverageRule
}

private let whereProductionScope = RuleScope { file in
    file.path.rawValue.hasPrefix("Apple/Apps/Where/") && file.path.rawValue.contains("/Sources/")
}

private let nonWhereProductionScope = RuleScope { file in
    !whereProductionScope.includes(file)
}

private let whereServicesConstructionScope = RuleScope
    .component(WhereComponent.whereCore)
    .union(.files(["Apple/Apps/Where/WhereUI/Sources/Preview/PreviewSupport.swift"]))

private let whereServicesCompositionOwnershipRule = Rules.files(
    "where.services_composition_ownership",
    severity: .error,
    summary: "Direct WhereServices construction and its test factory stay in Core and PreviewSupport.",
    scope: whereProductionScope.excluding(whereServicesConstructionScope),
) { file in
    functionCalls()
        .filter { match in
            let call = match.node
            switch call.calleeName {
                case "WhereServices", "WhereCore.WhereServices", "WhereServices.forTesting",
                     "WhereCore.WhereServices.forTesting":
                    return true
                case "Self.forTesting":
                    return isWhereServicesType("Self", at: call)
                case "forTesting":
                    let labels = call.arguments.prefix(2).map { $0.label?.text }
                    guard let member = call.calledExpression.as(MemberAccessExprSyntax.self),
                          member.base == nil, labels == ["store", "locationSource"]
                    else { return false }
                    return implicitFactoryResultType(of: call)
                        .map { isWhereServicesType($0, at: call) } ?? true
                default:
                    return false
            }
        }
        .matches(in: file)
        .map { match in
            match.failure(
                message: "WhereServices is constructed outside its allowed owners.",
                evidence: ViolationEvidence(
                    observed: "\(match.node.calledExpression.trimmedDescription)(...) in \(file.path.rawValue)",
                    expectation: "inject the assembled services outside WhereCore and PreviewSupport",
                ),
            )
        }
}

private func isWhereServicesType(_ spelling: String, at call: FunctionCallExprSyntax) -> Bool {
    let name = spelling == "Self" ? call.enclosingNominalName : spelling
    return name == "WhereServices" || name == "WhereCore.WhereServices"
}

/// An explicitly typed binding or direct function return can disambiguate another type's
/// factory with the same labels. Calls nested in an argument have only their syntax to go on.
private func implicitFactoryResultType(of call: FunctionCallExprSyntax) -> String? {
    if let binding = call.parent?.as(InitializerClauseSyntax.self)?.parent?
        .as(PatternBindingSyntax.self)
    {
        return binding.bumper.explicitTypeShape?.outerTypeName
    }
    let item = call.parent?.as(ReturnStmtSyntax.self)?.parent ?? call.parent
    guard let body = item?.as(CodeBlockItemSyntax.self)?.parent?.parent?.as(CodeBlockSyntax.self),
          let function = body.parent?.as(FunctionDeclSyntax.self) else { return nil }
    return function.signature.returnClause?.type.bumper.typeShape.outerTypeName
}

private let whereLoggingScope = RuleScope
    .under("Apple/Apps/Where/RegionKit/Sources/Logging")
    .union(.under("Apple/Apps/Where/Where/Sources/Logging"))
    .union(.under("Apple/Apps/Where/WhereCore/Sources/Logging"))
    .union(.under("Apple/Apps/Where/WhereUI/Sources/Logging"))
    .union(.under("Apple/Apps/Where/WhereIntents/Sources/Logging"))
    .union(.under("Apple/Apps/Where/WhereWidgets/Sources/Logging"))
    .union(.under("Apple/Apps/Where/WhereShareExtension/Sources/Logging"))

private let productionStoreOpeningPaths: Set<RelativeFilePath> = [
    "Apple/Apps/Where/WhereUI/Sources/Launch/WhereLaunch.swift",
    "Apple/Apps/Where/WhereShareExtension/Sources/ShareEvidenceModel.swift",
]

private let productionStoreOpeningRule = Rules.files(
    "where.production_store_opening",
    severity: .error,
    summary: "Production SwiftData stores open only at the app and share-extension composition roots.",
    scope: whereProductionScope,
) { file in
    functionCalls()
        .filter { match in
            match.node.calledExpression.trimmedDescription == "SwiftDataStore.make"
                && !productionStoreOpeningPaths.contains(file.path)
        }
        .matches(in: file)
        .map { match in
            match.failure(
                message: "SwiftDataStore.make is called outside a process composition root.",
                evidence: ViolationEvidence(
                    observed: "SwiftDataStore.make in \(file.path.rawValue)",
                    expectation: "open the production store in WhereLaunch or ShareEvidenceModel",
                ),
            )
        }
}

private let documentedUnsafeConcurrencyPaths: Set<RelativeFilePath> = [
    "Apple/Apps/Where/WhereCore/Sources/DataResolution/DataIssueScanner.swift",
    "Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift",
    "Apple/Apps/Where/WhereCore/Sources/RegionAttribution.swift",
    "Apple/Apps/Where/WhereUI/Sources/Model/WhereSession.swift",
    "Apple/Apps/Where/WhereUI/Sources/Model/YearReportModel.swift",
]

private let checkedConcurrencyBoundaryRule = Rules.files(
    "where.checked_concurrency_boundaries",
    severity: .error,
    summary: "Unchecked concurrency escape hatches stay inside documented lifecycle boundaries.",
    scope: whereProductionScope,
) { file in
    let preconcurrencyFailures = SyntaxQuery<AttributeSyntax>()
        .filter { match in
            match.node.attributeName.trimmedDescription == "preconcurrency"
        }
        .matches(in: file)
        .map { match in
            match.failure(
                message: "Production code uses an @preconcurrency escape hatch.",
                evidence: ViolationEvidence(
                    observed: match.node.trimmedDescription,
                    expectation: "use checked Swift concurrency",
                ),
            )
        }

    let unsafeNonisolatedFailures = SyntaxQuery<DeclModifierSyntax>()
        .filter { match in
            match.node.name.text == "nonisolated"
                && match.node.tokens(viewMode: .sourceAccurate).contains { $0.text == "unsafe" }
                && !documentedUnsafeConcurrencyPaths.contains(file.path)
        }
        .matches(in: file)
        .map { match in
            match.failure(
                message: "nonisolated(unsafe) is outside a documented lifecycle boundary.",
                evidence: ViolationEvidence(
                    observed: match.node.trimmedDescription,
                    expectation: "checked isolation or a documented existing boundary",
                ),
            )
        }

    return preconcurrencyFailures + unsafeNonisolatedFailures
}

private let gregorianCalendarRule = Rules.files(
    "where.gregorian_calendar",
    severity: .error,
    summary: "Where day and year calculations do not use the device's potentially non-Gregorian current calendar.",
    scope: whereProductionScope,
) { file in
    SyntaxQuery<MemberAccessExprSyntax>()
        .filter { match in
            match.node.base?.trimmedDescription == "Calendar"
                && match.node.declName.baseName.text == "current"
        }
        .matches(in: file)
        .map { match in
            match.failure(
                message: "Where uses Calendar.current instead of an explicit Gregorian calendar.",
                evidence: ViolationEvidence(
                    observed: match.node.trimmedDescription,
                    expectation: "an injected Gregorian calendar or Calendar.whereIntents",
                ),
            )
        }
}

private let whereStoreMutatingMethods: Set<String> = [
    "add",
    "write",
    "setManualDay",
    "clearManualDay",
    "clear",
    "clearAll",
    "setIssueDismissed",
    "restoreDismissedIssue",
    "setTrackedRegion",
    "setPrimaryRegions",
    "addSampleAttributionRevision",
]

private let storeTransactionBoundaryRule = Rules.files(
    "where.store_transaction_boundary",
    severity: .error,
    summary: "WhereStore mutations occur inside a transaction helper on store.",
    scope: whereProductionScope,
) { file in
    functionCalls()
        .filter { match in
            guard
                let access = match.node.calledExpression.as(MemberAccessExprSyntax.self),
                ["store", "self.store"].contains(access.base?.trimmedDescription),
                whereStoreMutatingMethods.contains(access.declName.baseName.text)
            else {
                return false
            }
            return !isInsideStoreTransaction(match.node)
        }
        .matches(in: file)
        .map { match in
            match.failure(
                message: "WhereStore mutation occurs outside a store transaction.",
                evidence: ViolationEvidence(
                    observed: match.node.calledExpression.trimmedDescription,
                    expectation: "call the mutation inside store.perform { ... } or store.performInCurrentGeneration { ... }",
                ),
            )
        }
}

private func isInsideStoreTransaction(_ node: FunctionCallExprSyntax) -> Bool {
    var ancestor = Syntax(node).parent
    while let current = ancestor {
        if
            let call = current.as(FunctionCallExprSyntax.self),
            let access = call.calledExpression.as(MemberAccessExprSyntax.self),
            ["store", "self.store"].contains(access.base?.trimmedDescription),
            ["perform", "performInCurrentGeneration"].contains(access.declName.baseName.text)
        {
            return true
        }
        ancestor = current.parent
    }
    return false
}

private let appShortcutsProviderOwnershipRule = Rules.files(
    "where.app_shortcuts_provider_ownership",
    severity: .error,
    summary: "AppShortcutsProvider conformances live in the Where app target.",
    scope: whereProductionScope,
) { file in
    guard file.component.rawValue != WhereComponent.app.rawValue else { return [] }
    return SyntaxQuery<InheritedTypeSyntax>()
        .filter { $0.node.type.trimmedDescription == "AppShortcutsProvider" }
        .matches(in: file)
        .map { match in
            match.failure(
                message: "AppShortcutsProvider conformance is outside the Where app target.",
                evidence: ViolationEvidence(
                    observed: file.path.rawValue,
                    expectation: "a source owned by the Where app component",
                ),
            )
        }
}

private let loggingFacadeRule = Rules.files(
    "where.logging_facade",
    severity: .error,
    summary: "Where production logging goes through its typed Periscope facades.",
    scope: whereProductionScope,
) { file in
    let rawLoggingImports = SyntaxQuery<ImportDeclSyntax>()
        .filter { $0.node.path.trimmedDescription == "OSLog" }
        .matches(in: file)
        .map { match in
            match.failure(
                message: "Where production code imports OSLog directly.",
                evidence: ViolationEvidence(
                    observed: "import OSLog",
                    expectation: "WhereLog or RegionLog",
                ),
            )
        }

    let printCalls = functionCalls()
        .filter { $0.node.calledExpression.trimmedDescription == "print" }
        .matches(in: file)
        .map { match in
            match.failure(
                message: "Where production code prints directly.",
                evidence: ViolationEvidence(
                    observed: "print",
                    expectation: "a typed WhereLog or RegionLog event",
                ),
            )
        }

    return rawLoggingImports + printCalls
}

private let previewScope = RuleScope
    .component(WhereComponent.whereUI)
    .union(.component(WhereComponent.whereWidgetUI))
    .union(.component(WhereComponent.widgets))

private let previewCoverageRule = Rules.files(
    "where.preview_coverage",
    severity: .error,
    summary: "Every WhereUI, WhereWidgetUI, or widget source file declaring a previewable component includes a #Preview.",
    scope: previewScope,
) { file in
    let previewableDeclarations = SyntaxQuery<StructDeclSyntax>()
        .filter { match in
            let inheritedTypes = match.node.inheritanceClause?.inheritedTypes ?? []
            return inheritedTypes.contains { inherited in
                ["View", "Widget", "WidgetBundle"].contains(inherited.type.trimmedDescription)
            }
        }
        .matches(in: file)
    let hasPreviewDeclaration = !SyntaxQuery<MacroExpansionDeclSyntax>()
        .filter { match in match.node.macroName.text == "Preview" }
        .matches(in: file)
        .isEmpty
    let hasPreviewExpression = !SyntaxQuery<MacroExpansionExprSyntax>()
        .filter { match in match.node.macroName.text == "Preview" }
        .matches(in: file)
        .isEmpty
    let hasPreview = hasPreviewDeclaration || hasPreviewExpression

    guard !previewableDeclarations.isEmpty, !hasPreview else {
        return []
    }

    return previewableDeclarations.map { match in
        match.failure(
            message: "\(match.node.name.text) has no #Preview in its source file.",
            evidence: ViolationEvidence(
                observed: file.path.rawValue,
                expectation: "at least one #Preview in the same file",
            ),
        )
    }
}

/// Keep system geometry mapping in one adapter, shared by production and injected fixtures.
private let reservedRegionLayoutOwnershipRule = Rules.files(
    "where.reserved_region_layout_ownership",
    severity: .error,
    summary: "WhereUI reads system reserved regions through its shared geometry adapter.",
    scope: .component(WhereComponent.whereUI),
) { file in
    guard file.path.rawValue != "Apple/Apps/Where/WhereUI/Sources/Shared/AdaptivePaneGeometry.swift"
    else { return [] }
    return functionCalls()
        .filter { match in
            match.node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "reservedRegions"
        }
        .matches(in: file)
        .map { match in
            match.failure(
                message: "Reserved regions are read outside AdaptivePaneGeometry.",
                evidence: ViolationEvidence(
                    observed: file.path.rawValue,
                    expectation: "use AdaptivePaneGeometry or AdaptivePaneContainer",
                ),
            )
        }
}
