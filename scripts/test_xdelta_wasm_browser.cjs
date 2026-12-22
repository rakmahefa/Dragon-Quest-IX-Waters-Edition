#!/usr/bin/env node
"use strict";

// End-to-end smoke test of the generated WebAssembly worker using only a
// deterministic synthetic VCDIFF patch. No game ROM is used.
const fs = require("node:fs");
const path = require("node:path");
const crypto = require("node:crypto");
const { chromium } = require(process.env.PLAYWRIGHT_MODULE || "playwright");

async function main() {
  const fixtureDir = path.resolve(process.argv[2] || "");
  if (!fs.existsSync(path.join(fixtureDir, "source.bin")) ||
      !fs.existsSync(path.join(fixtureDir, "fixture.xdelta")) ||
      !fs.existsSync(path.join(fixtureDir, "target.bin"))) {
    throw new Error("Expected synthetic source, patch and target fixture files.");
  }

  const source = fs.readFileSync(path.join(fixtureDir, "source.bin"));
  const patch = fs.readFileSync(path.join(fixtureDir, "fixture.xdelta"));
  const expected = fs.readFileSync(path.join(fixtureDir, "target.bin"));
  const expectedHash = crypto.createHash("sha256").update(expected).digest("hex");

  const browser = await chromium.launch({headless: true, args: ["--no-sandbox"]});
  try {
    const page = await browser.newPage();
    page.on("pageerror", error => {
      process.stderr.write("Browser page error: " + error.stack + "\n");
    });
    page.on("console", message => {
      process.stderr.write("Browser console [" + message.type() + "]: " + message.text() + "\n");
    });
    page.on("requestfailed", request => {
      process.stderr.write("Browser request failed: " + request.url() + " " + request.failure()?.errorText + "\n");
    });
    page.on("worker", worker => {
      worker.on("console", message => {
        process.stderr.write("Worker console [" + message.type() + "]: " + message.text() + "\n");
      });
    });

    const response = await page.goto(
      "http://127.0.0.1:8765/prepare-engine/app/index.html",
      {waitUntil: "load"}
    );
    if (!response || !response.ok()) {
      throw new Error("Generated patcher app did not load over the local test server.");
    }

    const result = await page.evaluate(async ({sourceBase64, patchBase64}) => {
      const decode = (value) => {
        const binary = atob(value);
        const bytes = new Uint8Array(binary.length);
        for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
        return bytes;
      };

      const sourceFile = new File([decode(sourceBase64)], "source.bin");
      const patchFile = new File([decode(patchBase64)], "fixture.xdelta");

      return await new Promise((resolve, reject) => {
        const worker = new Worker("./xdelta3.worker.js", {type: "module"});
        const chunks = [];
        let total = 0;
        let settled = false;

        const fail = (message) => {
          if (settled) return;
          settled = true;
          worker.terminate();
          reject(new Error(message));
        };

        worker.onerror = event => fail("Worker error: " + JSON.stringify({
          message: event.message,
          filename: event.filename,
          lineno: event.lineno,
          colno: event.colno,
          error: event.error ? String(event.error) : null
        }));
        worker.onmessageerror = event => fail("Worker message error: " + String(event));
        worker.onmessage = async event => {
          const data = event.data;
          if (!data) return;

          if (data.final) {
            if (data.error) {
              fail(data.errorMessage || "xdelta WebAssembly decoder rejected the fixture.");
              return;
            }

            try {
              const output = new Uint8Array(total);
              let offset = 0;
              for (const chunk of chunks) {
                output.set(chunk, offset);
                offset += chunk.byteLength;
              }
              const digest = await crypto.subtle.digest("SHA-256", output);
              const hash = Array.from(new Uint8Array(digest))
                .map(byte => byte.toString(16).padStart(2, "0")).join("");
              settled = true;
              worker.terminate();
              resolve({size: output.byteLength, sha256: hash});
            } catch (error) {
              fail(error.message || String(error));
            }
            return;
          }

          const chunk = data.bytes instanceof Uint8Array
            ? data.bytes
            : new Uint8Array(data.bytes);
          chunks.push(chunk);
          total += chunk.byteLength;
        };

        worker.postMessage({
          command: "start",
          sourceFile,
          patchFile,
          disableChecksum: false
        });
      });
    }, {
      sourceBase64: source.toString("base64"),
      patchBase64: patch.toString("base64")
    });

    if (result.sha256 !== expectedHash || result.size !== expected.byteLength) {
      throw new Error(
        "WebAssembly round-trip mismatch: " +
        JSON.stringify({actual: result, expectedSha256: expectedHash, expectedSize: expected.byteLength})
      );
    }

    console.log(
      "Browser WebAssembly VCDIFF round-trip passed: " +
      "bytes=" + result.size + " sha256=" + result.sha256
    );
  } finally {
    await browser.close();
  }
}

main().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
