// Parse the supplied bytes only. Never run site code or resolve a historical tsconfig.
import { json } from 'node:stream/consumers';
import { parseTemplate } from 'astro-eslint-parser';
import postcss from 'postcss';
import values from 'postcss-value-parser';
import tseslint from 'typescript-eslint';

function style(code, names, unsupported) {
    function asset(token) {
        const value = token?.type === 'function' && token.value.toLowerCase() === 'url'
            ? token.nodes[0] : token;
        if (!value || !['string', 'word'].includes(value.type) || value.value.includes('\\')) {
            return unsupported();
        }
        const url = value.value;
        if (!/^(?:[a-z]+:|#|\/\/)/i.test(url)) names.add(/^[./]/.test(url) ? url : './' + url);
    }

    const root = postcss.parse(code);
    root.walkAtRules(/^import$/i, rule => asset(values(rule.params).nodes[0]));
    root.walkDecls(decl => {
        values(decl.value).walk(token => {
            if (token.type === 'function' && token.value.toLowerCase() === 'url') asset(token);
        });
    });
}

function literal(node) {
    if (node?.type === 'Literal' && typeof node.value === 'string') return node.value;
    if (node?.type === 'TemplateLiteral' && !node.expressions.length) return node.quasis[0].value.cooked;
    throw new Error('Computed import');
}

function moduleURL(node) {
    return node?.type === 'NewExpression' && node.callee.name === 'URL'
        && node.arguments[1]?.object?.type === 'MetaProperty' && node.arguments[1]?.property.name === 'url';
}

const fs = new Set(['fs', 'fs/promises', 'node:fs', 'node:fs/promises']);
const reads = new Set(['readFileSync', 'readFile', 'createReadStream']);
const writes = new Set(['mkdtempSync', 'writeFileSync', 'rmSync']);

function imports(path, source) {
    const names = new Set();
    const bindings = new Map();
    const fileCalls = new Set();
    let complete = true;
    let readOnly = true;
    function unsupported() { complete = false; }

    function fileRead(arg) {
        // Follow only the language service's direct const binding. An arbitrary
        // computed checkout path is a reason to widen, never an empty read.
        const input = bindings.get(arg) ?? arg;
        if (moduleURL(input)) {
            // The URL also counts as a resource without a filesystem call.
            return;
        } else if (input.type === 'MemberExpression' && !input.computed
            && input.object?.object?.name === 'process' && input.object.property.name === 'env') {
            names.add('env:' + input.property.name);
        } else {
            const filename = literal(input);
            if (/^\/|[?#\\]/.test(filename)) return unsupported();
            names.add('/' + filename);
        }
    }

    function visit(node) {
        if (node.type === 'AssignmentExpression') readOnly = false;
        if (moduleURL(node)) {
            // A URL without "./" is still relative to the importing file.
            const name = decodeURIComponent(literal(node.arguments[0]).split(/[?#]/)[0]);
            if (/^(?:[a-z]+:|\/)|[\\?#]/i.test(name)) return unsupported();
            if (name.endsWith('/') || /(^|\/)\.{1,2}$/.test(name)) return;
            names.add(name.startsWith('.') ? name : './' + name);
        } else if (node.type === 'JSXElement') {
            const tag = node.openingElement;
            if (tag.name.name === 'style') {
                for (const child of node.children) if (child.type === 'JSXText') style(child.value, names, unsupported);
            } else if (tag.name.name === 'script') {
                const src = tag.attributes.find(a => a.name?.name === 'src');
                if (src) names.add(literal(src.value));
            }
        } else if (node.source && ['ImportDeclaration', 'ExportNamedDeclaration', 'ExportAllDeclaration',
            'ImportExpression', 'TSImportType'].includes(node.type)) {
            const name = literal(node.source);
            names.add(name);
            if (!fs.has(name)) return;
            if (!node.specifiers) throw new Error('Unknown filesystem import');
            for (const item of node.specifiers) {
                const method = item.imported?.name;
                if (reads.has(method) && !path.endsWith('.astro')) continue;
                if (!writes.has(method)) unsupported();
            }
        } else if (node.type === 'TSExternalModuleReference'
            || (node.type === 'CallExpression' && node.callee.name === 'require')) {
            const name = literal(node.expression ?? node.arguments[0]);
            if (fs.has(name)) throw new Error('Unverified filesystem binding');
            names.add(name);
        } else if (node.type === 'CallExpression') {
            const callee = node.callee;
            if (callee.object?.type === 'MetaProperty') throw new Error('Unsupported import.meta loader');
            // A receiver can expose its own stream without opening a file.
            if (fileCalls.delete(callee) || (node.arguments.length && reads.has(callee.name ?? callee.property?.name))) {
                fileRead(node.arguments[0]);
            }
        }
    }

    function inspect(node) {
        // A computed import cannot hide a known import elsewhere in the file.
        try { visit(node); } catch { unsupported(); }
    }

    if (path.endsWith('.css')) {
        style(source, names, unsupported);
    } else if (path.endsWith('.astro')) {
        const template = parseTemplate(source);
        template.walk(template.result.ast, inspect);
    } else {
        const { ast, visitorKeys, scopeManager } = tseslint.parser.parseForESLint(source, {
            filePath: path, sourceType: 'module', project: false, projectService: false,
        });
        for (const scope of scopeManager.scopes) {
            if (scope.set.get('process')?.defs.length) readOnly = false;
            for (const ref of scope.references) {
                const def = ref.resolved?.defs[0];
                // Every reference to a file reader must be a direct call.
                // Passing it on as a value leaves its inputs unverified.
                if (fs.has(def?.parent?.source?.value) && reads.has(def.node.imported?.name)) {
                    fileCalls.add(ref.identifier);
                }
                if (def?.parent?.kind === 'const') bindings.set(ref.identifier, def.node.init);
            }
        }
        function walk(node) {
            if (!node) return;
            inspect(node);
            for (const key of visitorKeys[node.type] ?? []) {
                const child = node[key];
                if (Array.isArray(child)) child.forEach(walk);
                else walk(child);
            }
        }
        walk(ast);
    }
    // Only a read-only adapter can forward an environment input as supplied.
    // Otherwise the checkout could have substituted a different path.
    const inputs = [...names].sort();
    if (!readOnly && inputs.some(name => name.startsWith('env:'))) unsupported();
    return { names: inputs, complete: complete && fileCalls.size === 0 };
}

const files = await json(process.stdin);
process.stdout.write(JSON.stringify(files.map(([path, source]) => {
    try { return imports(path, source); }
    catch { return { names: [], complete: false }; }
})));
