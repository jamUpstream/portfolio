import assert from "node:assert/strict";
import { test } from "node:test";
import { avatarSchema } from "../src/lib/admin/avatar.ts";

const limits = { hair: 2, hat: 2, top: 2, glasses: 1, bag: 1, skin: 5, hairColor: 5, hatColor: 7, shirt: 7, pants: 7, shoes: 7 };

test("complete avatar saves accept only integer choices within the editor's range", () => {
  assert.deepEqual(avatarSchema.parse(limits), limits);
  for (const [key, limit] of Object.entries(limits)) {
    for (let i = 0; i <= limit; i++) assert.ok(avatarSchema.safeParse({ ...limits, [key]: i }).success);
    for (const value of [-1, limit + 1, 0.5, "1", null, undefined, true]) {
      assert.equal(avatarSchema.safeParse({ ...limits, [key]: value }).success, false, key);
    }
  }
});

test("avatar payload cannot supply identity, settings or partial changes", () => {
  for (const value of [{ hair: 1 }, { ...limits, owner: true }, { ...limits, studio_url: "" }, null, []]) {
    assert.equal(avatarSchema.safeParse(value).success, false);
  }
});
