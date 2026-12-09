import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { createMemoryStore, createWallet, shortGifts } from "../web/gift-wallet.mjs";
import { AREA_COUNT, BUNDLE, conserved, plan, newProfile, SONG_LIMITS, START_GIFTS } from "../web/gift-wallet-core.mjs";

const fixture = JSON.parse(readFileSync(new URL("../planning/world/examples.json", import.meta.url)));
const wallet = () => createWallet(createMemoryStore(), { channel: null });
const triple = ({ owned, ready, dispatched }) => [owned, ready, dispatched];

test("E01 a new profile is granted five million gifts exactly once, even when two tabs open together", async () => {
  const store = createMemoryStore();
  const first = createWallet(store, { channel: null });
  const second = createWallet(store, { channel: null });
  const [a, b] = await Promise.all([first.summary(), second.summary()]);
  assert.deepEqual(triple(a), fixture.wallet.start);
  assert.deepEqual(triple(b), fixture.wallet.start);
  assert.equal(store.tables.profile.size, 1);
  assert.deepEqual(triple(await first.summary()), [START_GIFTS, 0, 0]);
});

test("the design example: delivery 52, send 3,632 to Tuvalu, punch 3", async () => {
  const w = wallet();
  const tuvalu = fixture.population.samples["798"][0];
  const steps = fixture.wallet.steps;
  // Practice is free: no run, no change.
  assert.deepEqual(triple(await w.summary()), steps[0][2]);
  const run = await w.startRun({ kind: "delivery", songId: "jingle" });
  assert.ok(run.ok);
  const settled = await w.finishRun(run.receipt.runId, steps[1][1]);
  assert.deepEqual(triple(settled.receipt.balances), steps[1][2]);
  const sent = await w.dispatch({ areaId: "798", amount: steps[2][1], target: tuvalu });
  assert.ok(sent.ok && sent.receipt.completed && sent.receipt.firstArrival);
  assert.deepEqual(triple(sent.receipt.balances), steps[2][2]);
  const punch = await w.startRun({ kind: "punch" });
  const earned = await w.finishRun(punch.receipt.runId, steps[3][1]);
  assert.deepEqual(triple(earned.receipt.balances), steps[3][2]);
  assert.deepEqual(await w.deliveries(), { "798": tuvalu });
});

test("E04/E09 a finished run settles once; retries return the original receipt and different results are refused", async () => {
  const w = wallet();
  const { receipt: { runId } } = await w.startRun({ kind: "delivery", songId: "carol" });
  const first = await w.finishRun(runId, 52);
  const again = await w.finishRun(runId, 52);
  assert.equal(again.ok, true);
  assert.equal(again.receipt.replayed, true);
  assert.deepEqual(again.receipt.balances, first.receipt.balances);
  assert.equal((await w.finishRun(runId, 53)).code, "RUN_CONFLICT");
  assert.deepEqual(triple(await w.summary()), [4_480_000, 520_000, 0]);
});

test("canceled or unknown runs pay nothing, and over-limit results are refused", async () => {
  const w = wallet();
  const { receipt: { runId } } = await w.startRun({ kind: "delivery", songId: "carol" });
  assert.ok((await w.cancelRun(runId)).ok);
  assert.equal((await w.finishRun(runId, 10)).code, "RUN_CANCELED");
  assert.equal((await w.finishRun("missing", 1)).code, "UNKNOWN_RUN");
  const other = await w.startRun({ kind: "delivery", songId: "carol" });
  assert.equal((await w.finishRun(other.receipt.runId, SONG_LIMITS.carol + 1)).code, "INVALID_AMOUNT");
  assert.equal((await w.finishRun(other.receipt.runId, -1)).code, "INVALID_AMOUNT");
  assert.equal((await w.finishRun(other.receipt.runId, 1.5)).code, "INVALID_AMOUNT");
  assert.deepEqual(triple(await w.summary()), [START_GIFTS, 0, 0]);
});

test("formal songs need the chart maximum in stock; punch refills it", async () => {
  const w = wallet();
  for (let i = 0; i < 4; i += 1) {
    const run = await w.startRun({ kind: "delivery", songId: "jingle" });
    await w.finishRun(run.receipt.runId, SONG_LIMITS.jingle);
  }
  assert.equal((await w.summary()).owned, 0);
  const blocked = await w.startRun({ kind: "delivery", songId: "carol" });
  assert.equal(blocked.code, "INSUFFICIENT_STOCK");
  assert.equal(blocked.need, SONG_LIMITS.carol * BUNDLE);
  const punch = await w.startRun({ kind: "punch" });
  await w.finishRun(punch.receipt.runId, SONG_LIMITS.carol);
  assert.ok((await w.startRun({ kind: "delivery", songId: "carol" })).ok);
});

test("E05/E08 sending checks both the ready stock and the remaining target; the same id replays", async () => {
  const w = wallet();
  const run = await w.startRun({ kind: "delivery", songId: "jingle" });
  await w.finishRun(run.receipt.runId, 52);
  const target = 3632;
  for (const amount of [0, -1, 1.5, "1"]) {
    assert.equal((await w.dispatch({ areaId: "798", amount, target })).code, "INVALID_AMOUNT");
  }
  assert.equal((await w.dispatch({ areaId: "798", amount: 3633, target })).code, "OVER_TARGET");
  assert.equal((await w.dispatch({ areaId: "410", amount: 520_001, target: 6_446_600 })).code, "INSUFFICIENT_STOCK");
  const sent = await w.dispatch({ operationId: "send-1", areaId: "798", amount: 3632, target });
  const replay = await w.dispatch({ operationId: "send-1", areaId: "798", amount: 3632, target });
  assert.equal(replay.receipt.replayed, true);
  assert.deepEqual(replay.receipt.balances, sent.receipt.balances);
  assert.equal((await w.dispatch({ operationId: "send-1", areaId: "798", amount: 1, target })).code, "OPERATION_CONFLICT");
  assert.deepEqual(triple(await w.summary()), [4_480_000, 516_368, 3632]);
  assert.equal((await w.dispatch({ areaId: "798", amount: 1, target })).code, "OVER_TARGET");
});

test("E08 two tabs sending to the last remaining child: exactly one succeeds", async () => {
  const store = createMemoryStore();
  const [a, b] = [createWallet(store, { channel: null }), createWallet(store, { channel: null })];
  const run = await a.startRun({ kind: "delivery", songId: "carol" });
  await a.finishRun(run.receipt.runId, 1);
  await a.dispatch({ areaId: "798", amount: 3631, target: 3632 });
  const results = await Promise.all([a.dispatch({ areaId: "798", amount: 1, target: 3632 }),
    b.dispatch({ areaId: "798", amount: 1, target: 3632 })]);
  assert.deepEqual(results.map(result => result.ok).sort(), [false, true]);
  const summary = await a.summary();
  assert.equal(summary.dispatched, 3632);
  assert.equal(Object.values(await a.deliveries()).reduce((sum, sent) => sum + sent, 0), summary.dispatched);
});

test("E07 adult cohorts stay locked until every child area is complete", () => {
  let profile = { ...newProfile("p"), owned: 0, ready: AREA_COUNT, dispatched: START_GIFTS - AREA_COUNT };
  profile.completed = { child: AREA_COUNT - 1 };
  assert.equal(plan({ type: "dispatch", operationId: "x", areaId: "410", cohortId: "youth", amount: 1, target: 9 }, { profile }).code, "LOCKED_COHORT");
  const last = plan({ type: "dispatch", operationId: "y", areaId: "798", amount: 1, target: 3632 }, { profile, delivery: { sent: 3631 } });
  assert.ok(last.ok && last.receipt.unlocked);
  assert.equal(last.writes.profile.completed.child, AREA_COUNT);
  assert.ok(last.writes.profile.unlocked.includes("senior"));
  assert.ok(conserved(last.writes.profile));
});

test("conservation holds after every committed step", async () => {
  const store = createMemoryStore();
  const w = createWallet(store, { channel: null });
  for (let round = 0; round < 6; round += 1) {
    const punch = await w.startRun({ kind: "punch" });
    await w.finishRun(punch.receipt.runId, round * 7);
    const play = await w.startRun({ kind: "delivery", songId: round % 2 ? "carol" : "jingle" });
    await w.finishRun(play.receipt.runId, 30 + round);
    await w.dispatch({ areaId: String(100 + round), amount: 1234 * (round + 1), target: 10_000_000 });
    assert.ok(conserved(store.tables.profile.get("main")));
  }
});

test("short amounts read naturally in Korean", () => {
  assert.equal(shortGifts(4_480_000), "448만");
  assert.equal(shortGifts(516_368), "51.6만");
  assert.equal(shortGifts(3632), "3,632");
  assert.equal(shortGifts(250_000_000), "2.5억");
});
