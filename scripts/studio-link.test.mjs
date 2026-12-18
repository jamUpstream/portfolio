import assert from "node:assert/strict";
import { test } from "node:test";
import { studioHref } from "../src/lib/project-link.ts";

test("a pasted Studio address can include a path, or just a domain", () => {
  assert.equal(studioHref("  demo.vercel.app  "), "https://demo.vercel.app/");
  assert.equal(studioHref("https://studio.example.com/show?room=2"), "https://studio.example.com/show?room=2");
});

test("cleared, malformed and unsafe addresses hide the link", () => {
  for (const value of [null, undefined, "", " ", "#work", "/studio", "//site.example", "javascript:alert(1)",
    "data:text/plain,hello", "http://studio.example", "https://user:pass@studio.example", "https://bad host"]) {
    assert.equal(studioHref(value), null, String(value));
  }
});

test("HTTP is only accepted on loopback for local testing", () => {
  assert.equal(studioHref("http://127.0.0.1:4197/", true), "http://127.0.0.1:4197/");
  assert.equal(studioHref("http://localhost:4197", true), "http://localhost:4197/");
  assert.equal(studioHref("http://localhost.example.org:4197", true), null);
  assert.equal(studioHref("http://localhost:4197"), null);
});
