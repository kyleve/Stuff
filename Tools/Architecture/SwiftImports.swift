import Foundation
import SwiftParser
import SwiftSyntax

/// Visit every conditional branch. Imports in comments and macro test strings
/// are examples, while an import under #if still needs a declared dependency.
private final class Imports: SyntaxVisitor {
    var modules = Set<String>()

    override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
        if let module = node.path.first?.name.identifier?.name {
            modules.insert(module)
        }
        return .skipChildren
    }
}

let paths = try JSONDecoder().decode(
    [String].self,
    from: FileHandle.standardInput.readDataToEndOfFile(),
)
var imports: [String: Set<String>] = [:]
for path in paths {
    let visitor = Imports(viewMode: .sourceAccurate)
    try visitor.walk(Parser.parse(source: String(contentsOfFile: path, encoding: .utf8)))
    imports[path] = visitor.modules
}

try FileHandle.standardOutput.write(JSONEncoder().encode(imports))
