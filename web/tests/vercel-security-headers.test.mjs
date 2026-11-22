import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

test("SEC-HEADERS vercel.json configures baseline HTTP security headers", () => {
  const vercel = JSON.parse(
    readFileSync(resolve(process.cwd(), "vercel.json"), "utf8"),
  );
  assert.ok(Array.isArray(vercel.headers), "vercel.json must define headers");
  const globalRule = vercel.headers.find((h) => h.source === "/(.*)");
  assert.ok(globalRule, "Global /(.*) header rule must exist");
  const map = Object.fromEntries(
    globalRule.headers.map((h) => [h.key.toLowerCase(), h.value]),
  );
  assert.equal(map["x-content-type-options"], "nosniff");
  assert.equal(map["x-frame-options"], "DENY");
  assert.equal(map["referrer-policy"], "strict-origin-when-cross-origin");
  assert.ok(map["permissions-policy"], "Permissions-Policy must be set");
  assert.ok(
    map["strict-transport-security"]?.includes("max-age="),
    "Strict-Transport-Security must be set",
  );
});
