// Parse supplied bytes only. A historical Astro component must never execute.
import { json } from 'node:stream/consumers';
import { parseTemplate } from 'astro-eslint-parser';
import postcss from 'postcss';
import values from 'postcss-value-parser';
import ts from 'typescript';

function imports(path, source) {
    const names = new Set();
    function script(code) {
        const tree = ts.createSourceFile(path, code, ts.ScriptTarget.Latest, false, ts.ScriptKind.TS);
        if (tree.parseDiagnostics.length) throw new Error('Unsupported script');

        function literal(node) {
            if (!node || !ts.isStringLiteralLike(node)) throw new Error('Computed import');
            names.add(node.text);
        }

        function visit(node) {
            if (ts.isImportDeclaration(node) || ts.isExportDeclaration(node)) {
                if (node.moduleSpecifier) literal(node.moduleSpecifier);
            } else if (ts.isExternalModuleReference(node)) {
                literal(node.expression);
            } else if (ts.isImportTypeNode(node)) {
                literal(node.argument.literal);
            } else if (ts.isCallExpression(node)) {
                const callee = node.expression;
                if (callee.kind === ts.SyntaxKind.ImportKeyword || (ts.isIdentifier(callee) && callee.text === 'require')) {
                    literal(node.arguments[0]);
                } else if (ts.isPropertyAccessExpression(callee) && ts.isMetaProperty(callee.expression)) {
                    throw new Error('Unsupported import.meta loader');
                }
            }
            ts.forEachChild(node, visit);
        }
        visit(tree);
    }

    function style(code) {
        function asset(token) {
            const value = token?.type === 'function' && token.value.toLowerCase() === 'url'
                ? token.nodes[0] : token;
            if (!value || !['string', 'word'].includes(value.type) || value.value.includes('\\')) {
                throw new Error('Unsupported stylesheet reference');
            }
            names.add(value.value);
        }

        const root = postcss.parse(code);
        root.walkAtRules(/^import$/i, rule => asset(values(rule.params).nodes[0]));
        root.walkDecls(decl => {
            values(decl.value).walk(token => {
                if (token.type === 'function' && token.value.toLowerCase() === 'url') asset(token);
            });
        });
    }

    if (path.endsWith('.css')) {
        style(source);
    } else if (path.endsWith('.astro')) {
        const template = parseTemplate(source);
        const root = template.result.ast;
        template.walk(root, node => {
            if (node.type === 'Program') script(source.slice(node.start, node.end));
            if (node.type !== 'JSXElement') return;
            const tag = node.openingElement.name.name;
            for (const child of node.children) {
                if (child.type !== 'JSXText') continue;
                if (tag === 'style') style(child.value);
                if (tag === 'script') script(child.value);
            }
        });
    } else {
        script(source);
    }
    return [...names].sort();
}

const files = await json(process.stdin);
process.stdout.write(JSON.stringify(files.map(([path, source]) => {
    try { return imports(path, source); }
    catch { return null; }
})));
