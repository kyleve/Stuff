// One JSON line per pinned blob. Only bundled grammars run here. Source
// text, file names and fence labels never select modules, themes or paths.
import { once } from "node:events";
import { createHighlighter } from "shiki";

const languages = new Set([
  "swift", "python", "json", "jsonc", "yaml", "toml", "ruby", "shellscript",
  "javascript", "typescript", "jsx", "tsx", "html", "css", "xml", "sql",
  "rust", "go", "c", "cpp", "objective-c", "java", "kotlin", "diff",
  "markdown", "docker", "graphql", "lua", "scss", "php", "csharp",
]);
const highlighter = await createHighlighter({ langs: [], themes: [] });
const sourceLimit = 256 * 1024;
// A single control byte can cost six bytes in a JSON string.
const requestLimit = 6 * sourceLimit + 1024;
const runLimit = 20_000;
const responseLimit = 1280 * 1024;

function classify(scopes) {
  for (let index = scopes.length - 1; index >= 0; index--) {
    const scope = scopes[index];
    // Embedded expressions in strings have a fresh source scope.
    if (scope.startsWith("source.") || scope.startsWith("meta.embedded.")) break;
    if (scope.startsWith("comment.")) return "comment";
    if (scope.startsWith("string.")) return "string";
    if (/^(storage\.modifier\.attribute|entity\.other\.attribute-name|support\.type\.property-name|entity\.name\.(tag|decorator)|meta\.(annotation|attribute))\./.test(scope)) return "attribute";
    if (/^(entity\.name\.(class|type|enum|struct|interface)|entity\.other\.inherited-class|support\.(class|type))\./.test(scope)) return "type";
    if (/^(entity\.name\.(function|method)|support\.function)\./.test(scope)) return "function";
    if (/^(constant\.(numeric|language)|support\.constant)\./.test(scope)) return "literal";
    if (/^(keyword\.(?!operator\.)|storage\.(type|modifier)\.|variable\.language\.)/.test(scope)) return "keyword";
  }
}

async function highlight({ language, source }) {
  if (!languages.has(language) || typeof source !== "string" ||
      Buffer.byteLength(source) > sourceLimit || source.includes("\0")) return null;
  const lines = source.split("\n", 25_001);
  if (lines.length > 25_000) return null;
  // Keep the parent free to discard a slow worker. These additional limits
  // let the worker recover on its own from expensive generated source.
  const deadline = performance.now() + 2000;
  // Markdown resolves fenced languages lazily. Give it the same grammars
  // regardless of which files the reviewer happened to open first.
  if (language === "markdown") await highlighter.loadLanguage(...languages);
  else await highlighter.loadLanguage(language);
  const grammar = highlighter.getLanguage(language);
  let state = null;
  const runs = [];
  for (const [index, raw] of lines.entries()) {
    if (raw.length > 8192 || performance.now() > deadline) return null;
    const text = raw.endsWith("\r") ? raw.slice(0, -1) : raw;
    const result = grammar.tokenizeLine(text, state, 150);
    if (result.stoppedEarly) return null;
    state = result.ruleStack;
    // TextMate columns count UTF-16 units, Git counts bytes. Walk the
    // line once, excluding the synthetic end-of-line used by the grammar.
    let column = 0, offset = 0;
    for (const token of result.tokens) {
      const kind = classify(token.scopes);
      if (!kind) continue;
      const start = token.startIndex;
      const end = Math.min(token.endIndex, text.length);
      if (end <= start) continue;
      if (column > start || isLowSurrogate(text, start) || isLowSurrogate(text, end)) return null;
      offset += Buffer.byteLength(text.slice(column, start));
      const length = Buffer.byteLength(text.slice(start, end));
      const previous = runs.at(-1);
      if (previous?.line === index + 1 && previous.kind === kind &&
          previous.start + previous.length === offset) {
        previous.length += length;
      } else {
        if (runs.length >= runLimit) return null;
        runs.push({ line: index + 1, start: offset, length, kind });
      }
      column = end;
      offset += length;
    }
  }
  return runs;
}

function isLowSurrogate(text, column) {
  const unit = text.charCodeAt(column);
  return unit >= 0xdc00 && unit <= 0xdfff;
}

// Bound incomplete frames as well as decoded requests. There is only one
// outstanding request per worker, so a failed write closes the session.
let fragments = [];
let size = 0;
for await (const bytes of process.stdin) {
  let cursor = 0;
  while (cursor < bytes.length) {
    const end = bytes.indexOf(10, cursor);
    const chunk = bytes.subarray(cursor, end === -1 ? bytes.length : end);
    size += chunk.length;
    if (size > requestLimit) process.exit(1);
    fragments.push(chunk);
    if (end === -1) break;
    let reply;
    try {
      reply = JSON.stringify(await highlight(JSON.parse(Buffer.concat(fragments, size))));
    } catch {
      // The caller falls back to plain text. Never print source or grammar errors.
      reply = "null";
    }
    fragments = [];
    size = 0;
    cursor = end + 1;
    if (!process.stdout.write((reply.length <= responseLimit ? reply : "null") + "\n")) {
      await once(process.stdout, "drain");
    }
  }
}
highlighter.dispose();
