/**
 * Visual smoke test for actual Godot Web export.
 * Run by GitHub Actions; never replaces human UI acceptance.
 * Uses Chromium with SwiftShader WebGL support in CI.
 */
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { chromium } from "playwright";

const base = process.env.DEMO_URL ?? "http://127.0.0.1:8765/";
const out = path.resolve("build/screenshots");
fs.mkdirSync(out, { recursive: true });
const errors = [];
const browser = await chromium.launch({
  headless: true,
  args: [
    "--no-sandbox",
    "--enable-webgl",
    "--enable-unsafe-swiftshader",
    "--use-gl=angle",
    "--use-angle=swiftshader",
  ],
});
try {
  for (const [name, width, height] of [
    ["desktop", 1366, 768],
    ["mobile", 390, 844],
  ]) {
    const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: 1 });
    page.on("pageerror", (err) => errors.push(`${name}: pageerror ${err.message}`));
    page.on("console", (msg) => {
      const txt = msg.text();
      if (msg.type() === "error" && /(?:WebGL.+(?:failed|not supported)|failed to (?:load|initialize)|unhandled rejection|RuntimeError)/i.test(txt)) {
        errors.push(`${name}: console ${txt}`);
      }
    });
    await page.goto(base, { waitUntil: "domcontentloaded", timeout: 45000 });
    await page.locator("canvas").first().waitFor({ state: "visible", timeout: 45000 });
    await page.waitForTimeout(8000);
    const state = await page.evaluate(() => {
      const canvas = document.querySelector("canvas");
      const rect = canvas?.getBoundingClientRect();
      return { canvasWidth: canvas?.width ?? 0, canvasHeight: canvas?.height ?? 0, rectWidth: rect?.width ?? 0, rectHeight: rect?.height ?? 0 };
    });
    assert(state.canvasWidth > 0 && state.canvasHeight > 0, `${name}: blank canvas dimensions`);
    assert(state.rectWidth > 0 && state.rectHeight > 0, `${name}: canvas hidden`);
    await page.screenshot({ path: path.join(out, `${name}-intro.png`) });
    if (name === "desktop") {
      // Intro button sits in the right-hand portrait panel; take a second
      // screenshot after a best-effort click (not a gameplay success assertion).
      await page.mouse.click(1030, 525);
      await page.waitForTimeout(1200);
      await page.screenshot({ path: path.join(out, "desktop-after-click.png") });
    }
    console.log(`VISUAL SMOKE ${name}: canvas ${JSON.stringify(state)}, screenshot saved`);
    await page.close();
  }
  if (errors.length) throw new Error(errors.join("\n"));
  console.log("VISUAL SMOKE PASSED");
} finally {
  await browser.close();
}
