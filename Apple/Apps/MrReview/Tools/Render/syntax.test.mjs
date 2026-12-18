import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

const args = [
  "--permission", "--allow-fs-read=" + fileURLToPath(new URL("../../../../../node_modules", import.meta.url)),
  "--max-old-space-size=192", fileURLToPath(new URL("syntax.mjs", import.meta.url)),
];

function run(...requests) {
  const input = requests.map(([language, source]) => JSON.stringify({ language, source }) + "\n").join("");
  const processResult = spawnSync(process.execPath, args, { input, timeout: 10_000 });
  assert.equal(processResult.status, 0, processResult.stderr.toString());
  const responses = processResult.stdout.toString().trimEnd().split("\n").map(line => JSON.parse(line));
  assert.equal(responses.length, requests.length);
  return responses;
}

// Decode using the original file's bytes, as a reader does. Every span
// must be ordered and fit its line without splitting a Unicode scalar.
function spans(source, runs) {
  const lines = source.split(/\r?\n/).map(line => Buffer.from(line));
  const decoder = new TextDecoder("utf-8", { fatal: true });
  let previousLine = 0, previousEnd = 0;
  return runs.map(({ line, start, length, kind }) => {
    assert.ok(line > previousLine || (line === previousLine && start >= previousEnd));
    assert.ok(line >= 1 && line <= lines.length);
    assert.ok(start >= 0 && length > 0 && start + length <= lines[line - 1].length);
    previousLine = line;
    previousEnd = start + length;
    return [kind, decoder.decode(lines[line - 1].subarray(start, start + length))];
  });
}

test("Swift roles use UTF-8 columns through emoji, accents, CRLF and multiline comments", () => {
  const source = '@MainActor func load() -> String {\r\nlet text = "🌟" // café\r\n/* foo\r\nlet hi = 1\r\n*/ return 42\r\n}';
  const [runs] = run(["swift", source]);
  assert.deepEqual(spans(source, runs), [
    ["attribute", "@MainActor"], ["keyword", "func"], ["function", "load"], ["type", "String"],
    ["keyword", "let"], ["string", '"🌟"'], ["comment", "// café"], ["comment", "/* foo"],
    ["comment", "let hi = 1"], ["comment", "*/"], ["keyword", "return"], ["literal", "42"],
  ]);
  assert.deepEqual(runs[6], { line: 2, start: 18, length: 8, kind: "comment" });
});

test("carry multiline string state within a blob but reset at the next side", () => {
  const old = 'let empty = """\nclass Name\n"""\n/*';
  const after = "let count = 4";
  const [before, next, plain] = run(["swift", old], ["swift", after], ["swift", "name"]);
  assert.deepEqual(spans(old, before)[2], ["string", "class Name"]);
  assert.deepEqual(spans(after, next), [["keyword", "let"], ["literal", "4"]]);
  assert.deepEqual(plain, []);
});

test("use the selected grammar on each message without interpreting the source", () => {
  const python = 'def run(count):\n    return "✨" # café';
  const json = '{"value":true}';
  const xml = '<svg width="80%"/>';
  const [functionRuns, jsonRuns, xmlRuns] = run(["python", python], ["json", json], ["xml", xml]);
  assert.deepEqual(spans(python, functionRuns), [
    ["keyword", "def"], ["function", "run"], ["keyword", "return"],
    ["string", '"✨"'], ["comment", "# café"],
  ]);
  assert.deepEqual(spans(json, jsonRuns), [["attribute", '"value"'], ["literal", "true"]]);
  assert.deepEqual(spans(xml, xmlRuns), [["attribute", "svg"], ["attribute", "width"], ["string", '"80%"']]);
});

test("Markdown fences use the same embedded grammar before and after visiting a Swift file", () => {
  const source = "```swift\nlet n = 42\n```";
  const [fresh, , warmed] = run(["markdown", source], ["swift", "return"], ["markdown", source]);
  assert.deepEqual(fresh, warmed);
  assert.deepEqual(spans(source, fresh), [["keyword", "let"], ["literal", "42"]]);
});

test("reject unknown grammars and expensive input, keeping the worker usable", () => {
  const responses = run(
    ["../swift", "let a = 1"], ["constructor", "2"], ["tla", "TRUE"], ["swift", "\0"],
    ["swift", "a".repeat(8193)], ["swift", "\n".repeat(25_001)],
    ["swift", "a\n".repeat(140_000)], ["json", "1,2,3,4,5,6,7,8,9,0,\n".repeat(2100)],
    ["swift", "return"],
  );
  assert.deepEqual(responses.slice(0, -1), Array(8).fill(null));
  assert.deepEqual(spans("return", responses.at(-1)), [["keyword", "return"]]);
});

test("bound an unfinished request before attempting to parse it", () => {
  const result = spawnSync(process.execPath, args, { input: "x".repeat(2_000_000), timeout: 5000 });
  assert.equal(result.status, 1);
  assert.equal(result.stdout.length, 0);
});
