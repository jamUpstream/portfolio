import assert from "node:assert/strict";
import { test } from "node:test";
import { studioOwnerEntry } from "../src/lib/admin/studio-owner.ts";

const ticket = "d90d7117-707c-4c6a-82f9-177131d4982a";

test("joining requires a current administrator session", async () => {
  const result = await studioOwnerEntry(null);
  assert.equal(result.ok, false);
  assert.equal(result.redirectTo, undefined);
});

test("a fresh owner ticket goes only to the approved root, in the fragment", async () => {
  const calls = [];
  const db = {
    rpc: async (...args) => {
      calls.push(args);
      return { data: ticket, error: null };
    },
  };
  for (let i = 0; i < 2; i++) {
    const result = await studioOwnerEntry(db);
    assert.equal(result.ok, true);
    assert.equal(result.redirectTo, "https://jam-ownstudio.vercel.app/#studio-ticket=" + ticket);
  }
  assert.deepEqual(calls, [["studio_owner_ticket"], ["studio_owner_ticket"]]);
});

test("malformed tickets and database failures never produce a redirect or leak details", async () => {
  for (const response of [
    { data: null }, { data: {} }, { data: "https://example.com" },
    { data: ticket + "&role=admin" }, { data: ticket, error: { message: "sensitive" } },
  ]) {
    const result = await studioOwnerEntry({ rpc: async () => response });
    assert.equal(result.ok, false);
    assert.equal(result.redirectTo, undefined);
    assert.ok(!JSON.stringify(result).includes(ticket));
    assert.ok(!JSON.stringify(result).includes("sensitive"));
  }
});
