import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtemp, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

async function render(type, input, allowed) {
  const cwd = await mkdtemp(join(tmpdir(), "review-figure-"));
  try {
    await writeFile(join(cwd, "input"), input);
    const result = spawnSync(process.execPath, [fileURLToPath(new URL("render.mjs", import.meta.url)), type], {
      cwd, timeout: 16000,
    });
    assert.equal(result.status, allowed ? 0 : 1);
    const output = readFile(join(cwd, "preview.png"));
    if (!allowed) {
      await assert.rejects(output, { code: "ENOENT" });
      return;
    }
    const png = await output;
    assert.equal(png.subarray(1, 4).toString(), "PNG");
    for (const offset of [16, 20]) {
      const dimension = png.readUInt32BE(offset);
      assert.ok(dimension > 0 && dimension <= 3072);
    }
  } finally {
    await rm(cwd, { recursive: true, force: true });
  }
}

const svg = body => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 120">${body}</svg>`;
test("local SVG including a referenced gradient", () =>
  render("image/svg+xml", svg('<defs><linearGradient id="g"/></defs><circle r="10" fill="url(#g)"/>'), true));
test("Mermaid with a decision", () =>
  render("text/vnd.mermaid", "flowchart TD\n A{Verified?} -->|Yes| B[Replace]\n A -->|No| C[Keep]", true));
for (const body of ['<script>alert(1)</script>', '<image href="https://example.org/a"/>',
  '<g onload="alert(1)"/>', '<foreignObject/>', '<style>@import "file:///private";</style>']) {
  test(`reject unsafe SVG ${body}`, () => render("image/svg+xml", svg(body), false));
}
test("reject unbounded dimensions", () =>
  render("image/svg+xml", svg("").replace("200", "500000"), false));
test("reject diagram configuration", () =>
  render("text/vnd.mermaid", "%%{init: {securityLevel: 'loose'}}%%\ngraph LR\na-->b", false));
