import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { deliveryStyle, earnedMilestone, formatPercent, nextMilestone, quoteDelivery, territoryMedal } from "../planning/world/dispatch-rules.mjs";
import { deliveryShower } from "../planning/world/dispatch-map-effects.mjs";

test("quantity boundaries choose up to 12, 24, and 48 visible gifts", () => {
  for (const [amount, tier, particles] of [[1, "small", 1], [2, "small", 2], [3, "small", 3], [9999, "small", 12],
    [10000, "medium", 24], [99999, "medium", 24], [100000, "large", 48], [520000, "large", 48]]) {
    assert.deepEqual([deliveryStyle(amount).id, deliveryStyle(amount).particles], [tier, particles]);
    assert.equal(deliveryShower(amount).drops.length, particles);
  }
});

test("only the highest newly reached milestone celebrates, and each exact threshold counts", () => {
  const target = 3632;
  for (const [previous, sent, level] of [[0, 1, "first"], [0, 363, "first"], [363, 364, "ten"],
    [364, 1815, null], [1815, 1816, "half"], [1816, 3631, null], [3631, 3632, "complete"],
    [0, 3632, "complete"], [0, 1816, "half"], [3632, 3632, null]]) {
    assert.equal(earnedMilestone(previous, sent, target)?.id ?? null, level);
  }
});

test("next star uses exact gift counts without rounding progress upward", () => {
  assert.equal(nextMilestone(0, 3632).amount, 364);
  assert.equal(nextMilestone(364, 3632).amount, 1452);
  assert.equal(nextMilestone(1816, 3632).amount, 1816);
  assert.equal(nextMilestone(3632, 3632), null);
});

test("the displayed progress agrees with every project percentage fixture", () => {
  const fixture = JSON.parse(readFileSync(new URL("../planning/world/examples.json", import.meta.url), "utf8"));
  for (const [sent, target, expected] of fixture.percent) assert.equal(formatPercent(sent, target), expected);
});

test("the country's territory is bronze on the first gift, silver at half, and gold only on completion", () => {
  for (const [sent, target, medal] of [[0, 3632, null], [1, 3632, "bronze"], [1815, 3632, "bronze"],
    [1816, 3632, "silver"], [3631, 3632, "silver"], [3632, 3632, "gold"], [2, 5, "bronze"], [3, 5, "silver"]]) {
    assert.equal(territoryMedal(sent, target), medal);
  }
});

test("preview cannot exceed stock or remaining recipients and accepts grouped whole numbers", () => {
  const available = { ready: 520000, sent: 0, target: 3632 };
  for (const raw of ["3,633", "-1", "1.5", "3,63", "0", "", "9007199254740993"]) {
    assert.equal(quoteDelivery(raw, available).valid, false);
  }
  assert.equal(quoteDelivery("３，６３２", available).amount, 3632);
  assert.equal(quoteDelivery("3,632", available).projected, 3632);
  assert.equal(quoteDelivery("5", { ...available, ready: 4 }).limit, 4);
});
