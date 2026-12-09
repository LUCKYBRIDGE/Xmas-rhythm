import test from "node:test";
import assert from "node:assert/strict";
import { receptionPlan, receivingPose } from "../planning/world/dispatch-receive-plan.mjs";

test("small gifts are exact and larger deliveries show a few large receivers", () => {
  assert.equal(receptionPlan(1).children.length, 1);
  assert.equal(receptionPlan(2).children.length, 2);
  assert.equal(receptionPlan(3632).children.length, 4);
  assert.equal(receptionPlan(10000).children.length, 6);
  assert.equal(receptionPlan(100000).children.length, 8);
  assert.equal(receptionPlan(520000).children.length, 9);
  assert.ok(new Set(receptionPlan(100000).children.map(({ delay }) => delay)).size > 6);
  assert.ok(receptionPlan(100000).sparks > receptionPlan(10000).sparks);
});

test("a catch visibly progresses through reach, contact, hold, bounce, and smile", () => {
  assert.deepEqual([-20, 0, 210, 430, 650, 1050, 1500, 2150].map(receivingPose), [0, 0, 1, 2, 3, 4, 5, 5]);
});

test("quantity controls catch staging, while milestones independently alter the finale", () => {
  const base = receptionPlan(3632);
  for (const [award, count] of [["first", 4], ["ten", 8], ["half", 12], ["complete", 16]]) {
    const plan = receptionPlan(3632, award);
    assert.deepEqual(plan.children, base.children);
    assert.equal(plan.milestone, award);
    assert.equal(plan.stars, count);
  }
  assert.equal(receptionPlan(100000).stars, 0);
});

test("the regional shot magnifies small countries more, keeps them framed, and landings stay inside the outline", async () => {
  const { destinationCamera, sampleLandings } = await import("../planning/world/dispatch-map.mjs");
  const viewport = { width: 800, height: 500 };
  const target = { x: 1, y: 1 };
  const large = { minX: .9, maxX: 1.1, minY: .9, maxY: 1.1 };
  const small = { minX: .999, maxX: 1.001, minY: .998, maxY: 1.002 };
  const continent = { minX: -2.4, maxX: 1.8, minY: -.8, maxY: 1.1 };
  const frame = destinationCamera(viewport, target, continent, 100);
  assert.ok(frame.x + continent.minX * frame.scale > 0);
  assert.ok(frame.x + continent.maxX * frame.scale < viewport.width);
  const close = destinationCamera(viewport, target, small, 100);
  assert.ok(close.scale > destinationCamera(viewport, target, large, 100).scale);
  assert.ok(Math.abs(close.x + close.scale - 400) < .01);
  const inside = ({ x, y }) => Math.abs(x - 1) + Math.abs(y - 1) < .06;
  const points = sampleLandings(target, large, 48, inside);
  assert.equal(points.length, 48);
  assert.ok(points.every(inside));
  assert.ok(new Set(points.map(({ x, y }) => [x, y].join(","))).size > 24);
});

test("the map camera reaches the country before dropping and catches precede settlement", async () => {
  const { dispatchPhase, TIMING } = await import("../planning/world/dispatch-map-effects.mjs");
  assert.equal(dispatchPhase(0), "launch");
  assert.equal(dispatchPhase(TIMING.launch), "flight");
  assert.equal(dispatchPhase(TIMING.approach), "approach");
  assert.equal(dispatchPhase(TIMING.drop), "drop");
  assert.equal(dispatchPhase(TIMING.receive), "receive");
  assert.equal(dispatchPhase(TIMING.arrival), "arrival");
  assert.ok(TIMING.finish - TIMING.receive >= 1600);
});
