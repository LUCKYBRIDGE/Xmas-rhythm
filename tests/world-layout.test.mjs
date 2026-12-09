import test from "node:test";
import assert from "node:assert/strict";
import { DEFAULT_LAYOUT, LAYOUT_KEY, readLayout, saveLayout } from "../planning/world/dispatch-layout.mjs";

const memory = (initial = {}) => {
  const values = new Map(Object.entries(initial));
  return { getItem: key => values.get(key) ?? null, setItem: (key, value) => values.set(key, value) };
};

test("house pins start hidden and disputed areas follow the claimants' medals", () => {
  const layout = readLayout(memory());
  assert.equal(layout.pins, false);
  assert.equal(layout.disputes, "medal");
  assert.equal(layout.view, "page");
});

test("saved layout survives a reload, and unknown or broken values fall back to defaults", () => {
  const storage = memory();
  saveLayout(storage, { ...DEFAULT_LAYOUT, view: "map", pins: true, disputes: "sparkle", list: false });
  assert.deepEqual(readLayout(storage), { ...DEFAULT_LAYOUT, view: "map", pins: true, disputes: "sparkle", list: false });
  assert.deepEqual(readLayout(memory({ [LAYOUT_KEY]: '{"view":"huge","disputes":"blue","pins":"yes"}' })), DEFAULT_LAYOUT);
  assert.deepEqual(readLayout(memory({ [LAYOUT_KEY]: "{broken" })), DEFAULT_LAYOUT);
  assert.deepEqual(readLayout({ getItem() { throw new Error("blocked"); } }), DEFAULT_LAYOUT);
});
