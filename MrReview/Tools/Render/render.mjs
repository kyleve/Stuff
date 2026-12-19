// One invocation handles one untrusted figure. Only the pinned Mermaid bundle
// runs as code. Rasterize SVG through the browser's inert image decoder.
import { readFile, writeFile } from "node:fs/promises";
import { randomBytes } from "node:crypto";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { chromium } from "playwright";

const require = createRequire(import.meta.url);
const timeout = setTimeout(() => process.exit(1), 12_000);
let browser;
try {
  const type = process.argv[2];
  const input = await readFile("input");
  if (input.length > 2_000_000) throw Error();
  let svg = new TextDecoder("utf-8", { fatal: true }).decode(input);
  if (type === "text/vnd.mermaid") {
    // Keep per-diagram configuration, links, callbacks and remote icons out.
    if (svg.length > 60_000 || /%%\s*\{|^\s*---|\b(?:click|href|javascript|https?|data)\s*[:\s]|<\s*\/?(?:script|iframe|img|object|svg)\b/im.test(svg)) throw Error();
  } else if (type !== "image/svg+xml" || /<!DOCTYPE|<!ENTITY|<\?xml-stylesheet/i.test(svg)) {
    throw Error();
  }

  browser = await chromium.launch({ chromiumSandbox: true, timeout: 5000 });
  const context = await browser.newContext({
    offline: true, serviceWorkers: "block", acceptDownloads: false,
    viewport: { width: 1200, height: 800 },
  });
  await context.route("**/*", route => route.abort());
  const page = await context.newPage();
  const nonce = randomBytes(24).toString("base64");
  await page.setContent(`<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'nonce-${nonce}'; img-src data:; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'"><body style="margin:0;background:white"></body>`);
  if (type === "text/vnd.mermaid") {
    const bundle = join(dirname(require.resolve("mermaid")), "mermaid.min.js");
    // DevTools evaluates trusted program text separately from the diagram.
    await page.evaluate(({ code, nonce }) => {
      const script = document.createElement("script");
      script.nonce = nonce;
      script.textContent = code;
      document.head.append(script);
      script.remove();
    }, { code: await readFile(bundle, "utf8"), nonce });
    svg = await page.evaluate(async source => {
      mermaid.initialize({
        startOnLoad: false, securityLevel: "strict", htmlLabels: false,
        maxTextSize: 60_000, maxEdges: 500, suppressErrorRendering: true,
      });
      return (await mermaid.render("diagram", source)).svg;
    }, svg);
  }

  const size = await page.evaluate(({ svg, authorSVG }) => {
    const doc = new DOMParser().parseFromString(svg, "image/svg+xml");
    const root = doc.documentElement;
    if (root.localName !== "svg" || root.namespaceURI !== "http://www.w3.org/2000/svg" ||
        doc.querySelector("parsererror,script,iframe,object,embed,animate,set,animateTransform") ||
        (authorSVG && doc.querySelector("foreignObject")) || doc.getElementsByTagName("*").length > 25000) throw Error();
    for (const element of doc.getElementsByTagName("*")) {
      for (const attr of element.attributes) {
        if (/^on/i.test(attr.localName) || (/^(href|src)$/i.test(attr.localName) && !attr.value.startsWith("#"))) throw Error();
      }
    }
    if (/@import|url\(\s*["']?(?!#)[^)]*\)/i.test(svg.replaceAll(/url\(\s*["']?#[\w.:-]+["']?\s*\)/gi, ""))) throw Error();
    const box = root.viewBox.baseVal;
    const width = box.width || root.width.baseVal.value;
    const height = box.height || root.height.baseVal.value;
    if (![width, height].every(n => Number.isFinite(n) && n > 0 && n <= 32000)) throw Error();
    // Explicit intrinsic dimensions also cover Mermaid's percentage-sized SVG.
    const scale = Math.min(2, 3072 / Math.max(width, height));
    root.setAttribute("width", String(Math.ceil(width * scale)));
    root.setAttribute("height", String(Math.ceil(height * scale)));
    root.style.maxWidth = "none";
    const image = new Image();
    image.src = "data:image/svg+xml;charset=utf-8," + encodeURIComponent(new XMLSerializer().serializeToString(root));
    document.body.replaceChildren(image);
    return { width: Math.ceil(width * scale), height: Math.ceil(height * scale) };
  }, { svg, authorSVG: type === "image/svg+xml" });
  await page.setViewportSize(size);
  await page.evaluate(async () => { await document.images[0].decode(); });
  const bytes = await page.screenshot({ type: "png", animations: "disabled", timeout: 4000 });
  if (bytes.length > 8_000_000) throw Error();
  await writeFile("preview.png", bytes, { flag: "wx", mode: 0o600 });
} catch {
  // The client can offer the source. Browser exceptions can contain private text.
  process.exitCode = 1;
} finally {
  await browser?.close();
  clearTimeout(timeout);
}
