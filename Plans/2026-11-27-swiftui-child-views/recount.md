# Reproduce the SwiftUI declaration counts

The [migration report](README.md#implementation-audit) says the helper
count fell from 194 to zero. This recipe checks what that number means.
It finds explicitly typed `some View` methods and properties with at least
five lines. It also compares the enclosing type of a `body` with the
filename. A zero here cannot rule out a long inline button, an inferred
view value or a misplaced child whose caller needs closer inspection.

## Run the count against one revision

Run the shell block from the repository root with the Xcode version in
`.xcode-version`. It compiles the Swift block below against Xcode's bundled
SwiftParser and SwiftSyntax, reads the **working copies** of tracked Swift
files and writes a tab-separated file in a temporary directory. Local
Swift edits will affect the result.

For historical numbers use clean sources from the indicated revision.
If the checkout predates this document, set `recipe` to the absolute path
of this Markdown file in a checkout that has it. The shell block reads the
first Swift code block in that file.

```sh
(
set -eu
recipe=Plans/2026-11-27-swiftui-child-views/recount.md
audit_dir=$(mktemp -d)
compiler=$(xcrun --find swiftc)
host_lib=${compiler%/bin/swiftc}/lib/swift/host
awk '/^```swift$/ {inside=1; next} inside && /^```$/ {exit} inside' "$recipe" > "$audit_dir/recount.swift"
"$compiler" -sdk "$(xcrun --sdk macosx --show-sdk-path)" \
  -I "$host_lib" -L "$host_lib" -Xlinker -rpath -Xlinker "$host_lib" \
  -module-cache-path "$audit_dir/cache" "$audit_dir/recount.swift" -o "$audit_dir/recount"
git ls-files -z -- '*.swift' > "$audit_dir/files"
"$audit_dir/recount" < "$audit_dir/files" > "$audit_dir/rows.tsv"
awk -F '\t' '{n[$1]++} END {
  print "Helpers", n["same-file"]+n["own-file"]+n["preserve"], "preserved", n["preserve"]+0
  print "Candidates", n["same-file"]+n["own-file"], "same-file", n["same-file"]+0, "own-file", n["own-file"]+0
  print "Named bodies to review", n["named-review"]+0
  print "Small named bodies for ownership review", n["small-named-review"]+0
}' "$audit_dir/rows.tsv"
printf 'Rows saved to %s\n' "$audit_dir/rows.tsv"
)
```

## Interpret the rows

Each row gives a category, source path, declaration or leading attribute
line, enclosing type, symbol and measured line count. The visitor counts
distinct nonblank lines occupied by tokens in the body, including internal
braces, branches and modifiers. It skips comment-only lines.

| Output category | What it selects | Baseline `5b1747d01` | Merge `46cd3ca1d` |
| --- | --- | ---: | ---: |
| `same-file` | Candidate helpers of 5–19 lines | 124 | 0 |
| `own-file` | Candidate helpers of at least 20 lines | 70 | 0 |
| `preserve` | Known modifier or protocol declarations identified by name and context | 14 | 14 |
| `named-review` | Large bodies in differently named files | 34 | 0 |
| `small-named-review` | Short bodies in matching files | 113 | 117 |

The shell summary includes preserved declarations in **Helpers**, giving
208 at baseline. **Candidates** removes those 14 to get 194. Review
[preserved declarations](audit.md#preserved-declaration-boundaries) if
new protocols or modifiers appear. The visitor recognizes the original
patterns by syntax.

Neither filename category identifies the caller. Use the
[small view examples](small-named-views.md) to distinguish a private child
from an independent screen, capture root or shared component. The
[later comparison](README.md#implementation-audit) shows how a new edit
can change the count after a successful migration.

## Declaration visitor

```swift
import Foundation
import SwiftParser
import SwiftSyntax

final class Recount: SyntaxVisitor {
    let path: String
    let location: SourceLocationConverter
    let nonblank: Set<Int>

    init(path: String, source: String, tree: SourceFileSyntax) {
        self.path = path
        location = SourceLocationConverter(fileName: path, tree: tree)
        nonblank = Set(source.components(separatedBy: "\n").enumerated().compactMap { index, text in
            text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : index + 1
        })
        super.init(viewMode: .sourceAccurate)
    }

    func owner(of declaration: some SyntaxProtocol) -> (name: String, inherits: [String]) {
        var current = declaration.parent
        while let node = current {
            current = node.parent
            let name: String
            let clause: InheritanceClauseSyntax?
            if let t = node.as(StructDeclSyntax.self) { (name, clause) = (t.name.text, t.inheritanceClause) }
            else if let t = node.as(ClassDeclSyntax.self) { (name, clause) = (t.name.text, t.inheritanceClause) }
            else if let t = node.as(EnumDeclSyntax.self) { (name, clause) = (t.name.text, t.inheritanceClause) }
            else if let t = node.as(ExtensionDeclSyntax.self) {
                (name, clause) = (t.extendedType.trimmedDescription, t.inheritanceClause)
            } else { continue }
            return (name, clause?.inheritedTypes.map { $0.type.trimmedDescription } ?? [])
        }
        return ("", [])
    }

    func inspect(_ node: some SyntaxProtocol, name: String, statements: CodeBlockItemListSyntax) {
        var lines = Set<Int>()
        for token in statements.tokens(viewMode: .sourceAccurate) where !token.text.isEmpty {
            let first = location.location(for: token.positionAfterSkippingLeadingTrivia).line
            let last = location.location(for: token.endPositionBeforeTrailingTrivia).line
            lines.formUnion(first...last)
        }
        let size = lines.intersection(nonblank).count
        guard size >= 5 else { return }
        let type = owner(of: node)
        let role: String
        if name == "body" {
            let stem = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
            guard node.is(PatternBindingSyntax.self) else { return }
            if size >= 20 && type.name != stem {
                role = "named-review"
            } else if size < 20 && type.name == stem {
                role = "small-named-review"
            } else { return }
        } else if type.name == "View" || (name == "content" && type.inherits.contains("WhereScreen"))
            || (name == "makeBody" && type.inherits.contains { ["ButtonStyle", "PrimitiveButtonStyle"].contains($0) }) {
            role = "preserve"
        } else {
            role = size < 20 ? "same-file" : "own-file"
        }
        let line = location.location(for: node.positionAfterSkippingLeadingTrivia).line
        print([role, path, String(line), type.name, name, String(size)].joined(separator: "\t"))
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        if node.signature.returnClause?.type.trimmedDescription == "some View", let body = node.body {
            inspect(node, name: node.name.text, statements: body.statements)
        }
        return .visitChildren
    }

    override func visit(_ node: PatternBindingSyntax) -> SyntaxVisitorContinueKind {
        guard node.typeAnnotation?.type.trimmedDescription == "some View", let block = node.accessorBlock
        else { return .visitChildren }
        let name = node.pattern.trimmedDescription
        switch block.accessors {
        case .getter(let statements): inspect(node, name: name, statements: statements)
        case .accessors(let getters):
            if let body = getters.first(where: { $0.accessorSpecifier.text == "get" })?.body {
                inspect(node, name: name, statements: body.statements)
            }
        @unknown default: preconditionFailure("Unexpected SwiftSyntax accessor in \(path)")
        }
        return .visitChildren
    }
}

for bytes in FileHandle.standardInput.readDataToEndOfFile().split(separator: 0) {
    let path = String(decoding: bytes, as: UTF8.self)
    let source = try String(contentsOfFile: path, encoding: .utf8)
    let tree = Parser.parse(source: source)
    precondition(!tree.hasError, "Could not parse \(path)")
    Recount(path: path, source: source, tree: tree).walk(tree)
}
```

## Recheck the inline review locations

The [inline index](audit.md#inline-review-locations) records a separate
inspection. For changed files, follow `ClosureExprSyntax` through call
arguments and both ordinary and labeled trailing closures. Read the call
and its overload to tell whether a closure supplies a label, action,
drawing operation or group of views.

Check branches, local bindings, concrete return types and siblings. A
short closure can sit inside a long chain of modifiers. For buttons,
follow the entire initializer and its modifiers, counting each code line
once. Compare with the [button inventory](buttons.md). One button can
account for several label and layout entries. A nested confirmation may
contain a second action with its own role.

Finally trace the caller that owns selection, presentation or ongoing
work. This is where source inspection and host tests supplement the
declaration counts.
