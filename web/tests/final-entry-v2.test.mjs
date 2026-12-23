import test from "node:test";
import assert from "node:assert/strict";
import {
  mkdtempSync,
  mkdirSync,
  writeFileSync,
  readFileSync,
  existsSync,
  rmSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { packageUniversal } from "../../scripts/package-universal-web.mjs";
function fixture() {
  const dir = mkdtempSync(join(tmpdir(), "statoo-final-entry-")),
    build = join(dir, "build"),
    output = join(dir, "output");
  mkdirSync(build);
  for (const f of [
    "index.html",
    "main.dart.js",
    "sqlite3.wasm",
    "sqflite_sw.js",
  ])
    writeFileSync(join(build, f), "QA");
  writeFileSync(
    join(build, "flutter_bootstrap.js"),
    '_flutter.buildConfig = {"builds":[{"compileTarget":"dart2js","renderer":"canvaskit","mainJsPath":"main.dart.js"}]};',
  );
  return {
    dir,
    build,
    output,
    legacy: join(dir, "absent"),
    landing: join(dir, "landing.html"),
  };
}
for (const id of ["./", "stable-identity", undefined]) {
  test(`RF_ENTRY packaged install starts Flutter and preserves identity ${id}`, () => {
    const x = fixture();
    try {
      const manifest = {
        name: "QA",
        start_url: "./",
        scope: "./",
        display: "standalone",
        ...(id === undefined ? {} : { id }),
      };
      writeFileSync(join(x.build, "manifest.json"), JSON.stringify(manifest));
      writeFileSync(x.landing, "<h1>Présentation QA</h1>");
      packageUniversal(x);
      const result = JSON.parse(readFileSync(join(x.output, "manifest.json")));
      assert.equal(result.start_url, "./app");
      assert.equal(result.id, id ?? "./");
      assert.equal(result.scope, "./");
      assert.equal(result.display, "standalone");
      assert.equal(
        JSON.parse(readFileSync(join(x.build, "manifest.json"))).start_url,
        "./",
        "source Flutter manifest stays valid without landing",
      );
      const sw = readFileSync(join(x.output, "sw.js"), "utf8");
      assert.match(sw, /app.html/);
      assert.match(sw, /manifest.json/);
    } finally {
      rmSync(x.dir, { recursive: true, force: true });
    }
  });
}
test("RF_ENTRY standalone Flutter bundle keeps its start URL when landing is absent", () => {
  const x = fixture();
  try {
    writeFileSync(
      join(x.build, "manifest.json"),
      JSON.stringify({ start_url: "./", id: "./" }),
    );
    packageUniversal(x);
    assert.equal(
      JSON.parse(readFileSync(join(x.output, "manifest.json"))).start_url,
      "./",
    );
  } finally {
    rmSync(x.dir, { recursive: true, force: true });
  }
});
test("RF_ENTRY incomplete test fixture without manifest remains packageable", () => {
  const x = fixture();
  try {
    writeFileSync(x.landing, "QA");
    assert.doesNotThrow(() => packageUniversal(x));
    assert.ok(existsSync(join(x.output, "app.html")));
  } finally {
    rmSync(x.dir, { recursive: true, force: true });
  }
});
for (const invalid of ["not-json", "null", "[]"]) {
  test(`RF_ENTRY invalid manifest ${invalid} is rejected before creating output`, () => {
    const x = fixture();
    try {
      writeFileSync(x.landing, "QA");
      writeFileSync(join(x.build, "manifest.json"), invalid);
      assert.throws(() => packageUniversal(x), /manifest\.json/);
      assert.equal(existsSync(x.output), false);
    } finally {
      rmSync(x.dir, { recursive: true, force: true });
    }
  });
}
test("RF_COPY landing describes the implemented draw and live entry without a fictitious timer or player skill model", () => {
  const html = readFileSync(
    new URL("../landing.html", import.meta.url),
    "utf8",
  );
  assert.doesNotMatch(html, /Saisie chronométrée|niveau individuel/);
  assert.match(html, /buteurs, passeurs et cartons/);
  assert.match(html, /effectifs équilibrés/);
});
