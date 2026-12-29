// Parse the grouped tests using the SwiftSyntax shipped with the selected Xcode.
import Foundation
import SwiftParser
import SwiftSyntax

private final class SuiteVisitor: SyntaxVisitor {
    var suites: Set<String> = []

    override func visit(_ attribute: AttributeSyntax) -> SyntaxVisitorContinueKind {
        guard ["Test", "Testing.Test"].contains(attribute.attributeName.trimmedDescription)
        else { return .skipChildren }

        // Xcode's case identifier starts with the outer Swift type, even for nested
        // suites and custom display names. Test code can also live in an extension.
        var parent = attribute.parent
        var suite: String?
        var function: FunctionDeclSyntax?
        while let ancestor = parent {
            if let declaration = ancestor.as(FunctionDeclSyntax.self) {
                function = declaration
            } else if let extended = ancestor.as(ExtensionDeclSyntax.self) {
                suite = extended.extendedType.firstToken(viewMode: .sourceAccurate)?.text
            } else if ancestor.isProtocol(DeclGroupSyntax.self),
                      let named = ancestor.asProtocol(NamedDeclSyntax.self)
            {
                suite = named.name.text
            }
            parent = ancestor.parent
        }
        if let suite {
            suites.insert(suite)
        } else if let function {
            // File-scope Swift Testing cases have no suite in the Xcode identifier.
            let labels = function.signature.parameterClause.parameters
                .map { $0.firstName.text + ":" }.joined()
            suites.insert("\(function.name.text)(\(labels))")
        }
        return .skipChildren
    }
}

/// The one edit for which we can keep an individual member isolated. Preserve
/// every byte outside a non-interpolated RHS in an existing test expectation.
private final class Expectations: SyntaxRewriter {
    override func visit(_ node: StringLiteralExprSyntax) -> ExprSyntax {
        guard node.segments.count == 1, node.segments.first?.is(StringSegmentSyntax.self) == true,
              let sequence = node.parent?.parent?.as(SequenceExprSyntax.self),
              sequence.elements.count == 3, sequence.elements.last?.id == node.id,
              sequence.elements.dropFirst().first?.as(BinaryOperatorExprSyntax.self)?
                  .operator.text == "==",
              let argument = sequence.parent?.as(LabeledExprSyntax.self),
              let macro = argument.parent?.parent?.as(MacroExpansionExprSyntax.self),
              macro.macroName.text == "expect", macro.arguments.first?.id == argument.id,
              let block = macro.parent?.parent?.parent?.as(CodeBlockSyntax.self),
              let function = block.parent?.as(FunctionDeclSyntax.self),
              function.body?.id == block.id, function.attributes.contains(where: {
                  $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "Test"
              })
        else { return ExprSyntax(node) }
        return ExprSyntax(StringLiteralExprSyntax(
            leadingTrivia: node.leadingTrivia,
            openingQuote: .stringQuoteToken(),
            segments: [.stringSegment(.init(content: .stringSegment("expected")))],
            closingQuote: .stringQuoteToken(),
            trailingTrivia: node.trailingTrivia,
        ))
    }
}

if CommandLine.arguments.dropFirst().first == "--expectations" {
    func normalized(_ path: String) throws -> Data? {
        let tree = try Parser.parse(source: String(contentsOfFile: path, encoding: .utf8))
        guard !tree.hasError else { return nil }
        return Data(Expectations().rewrite(tree).description.utf8)
    }
    var paths = CommandLine.arguments.dropFirst(2).makeIterator()
    while let old = paths.next() {
        guard let new = paths.next(), let original = try normalized(old),
              try normalized(new) == original else { exit(0) }
    }
    print("isolated")
    exit(0)
}

let files = try JSONDecoder().decode(
    [String: [String]].self,
    from: FileHandle.standardInput.readDataToEndOfFile(),
)
var inventory: [String: [String]] = [:]
for (module, paths) in files {
    let visitor = SuiteVisitor(viewMode: .sourceAccurate)
    for path in paths {
        let source = try String(contentsOfFile: path, encoding: .utf8)
        visitor.walk(Parser.parse(source: source))
    }
    inventory[module] = visitor.suites.sorted()
}

try FileHandle.standardOutput.write(contentsOf: JSONEncoder().encode(inventory))
