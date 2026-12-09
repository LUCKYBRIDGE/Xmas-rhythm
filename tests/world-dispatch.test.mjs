import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { deliveryStyle, earnedMilestone, formatPercent, nextMilestone, quoteDelivery, territoryMedal } from "../planning/world/dispatch-rules.mjs";
import { deliveryShower } from "../planning/world/dispatch-map-effects.mjs";

test("tiers keep their titles while visible gifts grow with the amount into a barrage", () => {
  for (const [amount, tier] of [[1, "small"], [9999, "small"], [10000, "medium"], [99999, "medium"], [100000, "large"], [520000, "large"]]) {
    assert.equal(deliveryStyle(amount).id, tier);
  }
  for (const amount of [1, 2, 3, 6]) assert.equal(deliveryShower(amount).drops.length, amount);
  const counts = [1, 10, 100, 1000, 10000, 100000, 520000, 5000000].map(amount => deliveryShower(amount).drops.length);
  for (let index = 1; index < counts.length; index += 1) assert.ok(counts[index] > counts[index - 1], counts.join());
  assert.ok(counts[6] >= 150, "half a million gifts should read as a barrage");
  assert.ok(counts.at(-1) <= 220);
  assert.ok(deliveryShower(520000).tier.intensity > deliveryShower(10000).tier.intensity);
  assert.equal(deliveryShower(9).drops.some(({ sky }) => sky), false);
  assert.ok(deliveryShower(520000).drops.some(({ sky }) => sky));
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
