import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { deliveryStyle, earnedMilestone, formatPercent, nextMilestone, quoteDelivery, territoryMedal } from "../planning/world/dispatch-rules.mjs";
import { deliveryShower, planGiftSweep, TIMING } from "../planning/world/dispatch-map-effects.mjs";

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

});

test("dispatch quantities change the release rhythm, then split continuous falls across the destination", () => {
  for (const [amount, cadence, streams] of [[1,360,0],[99,360,0],[100,220,0],[9999,220,0],
    [10000,95,1],[99999,95,1],[100000,0,2],[499999,0,2],[500000,0,3],[1000000000,0,3]]) {
    const flight = deliveryShower(amount);
    assert.equal(flight.tier.cadence, cadence);
    assert.equal(flight.tier.streams, streams);
    assert.ok(flight.drops.length <= 220);
    flight.drops.forEach((drop,i) => { drop.landing = { x: 50 + i, y: 220 }; });
    planGiftSweep(flight, undefined, { width:390, height:430 }, point=>point);
    assert.equal(new Set(flight.drops.map(drop => drop.lane)).size, Math.max(1,streams));
    if (streams > 1) {
      assert.ok(flight.drops[0].fan < 0 && flight.drops.at(-1).fan > 0);
      assert.ok(flight.lastRelease > 700);
    }
  }
});

test("gift landings follow the sweep and finish before the arrival celebration", () => {
  const span = { left: 20, top: 190, width: 350 };
  const viewport = { width: 390, height: 350 };
  const flight = deliveryShower(5_000_000);
  flight.drops.forEach((drop, index) => {
    drop.landing = { x: span.left + (index % 2) * span.width, y: 240 };
  });
  planGiftSweep(flight, span, viewport, point => point);
  for (const drop of flight.drops) {
    assert.ok(Number.isFinite(drop.mouth.x) && Number.isFinite(drop.mouth.y));
    assert.ok(drop.mouth.radius > 0 && drop.release >= 0);
    assert.ok(drop.landedAt >= drop.duration);
    assert.ok(drop.landedAt < TIMING.arrival - TIMING.drop);
  }
  const early = flight.drops.find(drop => drop.landing.x === span.left);
  const late = flight.drops.find(drop => drop.landing.x > span.left);
  assert.ok(early.landedAt - early.duration < late.landedAt - late.duration);
});

test("a single parcel leaves the moving sack and reaches the hand at catch time after resizing", () => {
  const flight = deliveryShower(1);
  const [drop] = flight.drops;
  drop.landing = { x: 160, y: 180 };
  drop.receiver = { hand: drop.landing, catchAt: TIMING.receive - TIMING.drop + 440 };
  for (const width of [360, 760, 360]) {
    const path = planGiftSweep(flight, undefined, { width, height: 400 }, point => point);
    const sleigh = path.at(drop.release);
    assert.ok(Math.hypot(drop.mouth.x - sleigh.x, drop.mouth.y - sleigh.y) < 30);
    assert.equal(drop.release + drop.duration, drop.receiver.catchAt);
    assert.ok(drop.landedAt < TIMING.arrival - TIMING.drop);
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

test("another destination excludes full countries and prefers one that can take the remaining load", async () => {
  const { nextDestinations } = await import("../planning/world/dispatch-rules.mjs");
  const places = [3, 21, 17, 11, 9, 4].map((target, index) => ({ id: String(index), target }));
  const pick = (sent, load) => nextDestinations(places, sent, "0", load).map(item => item.place.id);
  assert.deepEqual(pick({ "1": 21, "2": 3 }, 10), ["3", "2", "4"]);
  assert.deepEqual(pick({ "1": 21, "2": 3 }, 99), ["2", "3", "4"]);
  assert.deepEqual(pick({}, 0), []);
  assert.deepEqual(pick(Object.fromEntries(places.map(p => [p.id, p.target])), 1), []);
});
