import test from "node:test";
import assert from "node:assert/strict";
import { disputedAreas, landRings, neutralRings, ordinaryLines, specialLines } from "../planning/world/data/boundary-lines.mjs";
import { countries } from "../planning/world/data/world-countries.mjs";
import { disputeMedal, pointInNeutralArea, projectedPaths } from "../planning/world/dispatch-boundaries.mjs";

test("packaged coast, disputed areas and both boundary classes have usable geometry", () => {
  for (const [rows, minimum] of [[landRings.flat(), 3], [[...neutralRings, ...disputedAreas.map(([, rings]) => rings)].flat(), 3], [ordinaryLines, 2], [specialLines, 2]]) {
    assert.ok(rows.length > 20);
    assert.ok(rows.every(row => row.length % 2 === 0 && row.length >= minimum * 2
      && row.every((value, i) => Number.isFinite(value) && Math.abs(value) <= (i % 2 ? 90 : 180))));
  }
  const ordinary = new Set(ordinaryLines.map(line => JSON.stringify(line)));
  assert.ok(!specialLines.some(line => ordinary.has(JSON.stringify(line))));
});

test("border lines remain open and neutral areas keep their own bounded path", () => {
  class MockPath {
    calls = [];
    moveTo(...coordinates) { this.calls.push(["move", ...coordinates]); }
    lineTo(...coordinates) { this.calls.push(["line", ...coordinates]); }
    closePath() { this.calls.push(["close"]); }
  }
  const saved = globalThis.Path2D;
  globalThis.Path2D = MockPath;
  try {
    const polygon = [[0, 0, 4, 0, 4, 4, 0, 4]];
    const left = [[-8, -8, -4, -8, -4, -4, -8, -4]];
    const project = (x, y) => ({ x, y });
    const neutral = projectedPaths([polygon, left], project, true);
    const [line] = projectedPaths([[[0, 0, 3, 4]]], project, false);
    assert.deepEqual(line.path.calls, [["move", 0, 0], ["line", 3, 4]]);
    assert.deepEqual(neutral[0].path.calls.at(-1), ["close"]);
    const consulted = [];
    const canvas = { isPointInPath(path, x, y, rule) {
      consulted.push([path, x, y, rule]);
      return true;
    } };
    assert.equal(pointInNeutralArea(canvas, neutral, { x: 3, y: 2 }), true);
    assert.equal(pointInNeutralArea(canvas, neutral, { x: 5, y: 2 }), false);
    assert.deepEqual(consulted, [[neutral[0].path, 3, 2, "evenodd"]]);
  } finally {
    globalThis.Path2D = saved;
  }
});

function ringContains(ring, x, y) {
  let inside = false;
  for (let i = 0, j = ring.length - 2; i < ring.length; j = i, i += 2) {
    const [xi, yi, xj, yj] = [ring[i], ring[i + 1], ring[j], ring[j + 1]];
    if ((yi > y) !== (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) inside = !inside;
  }
  return inside;
}
const near = (line, x, y, radius) => line.some((value, i) => i % 2 === 0
  && Math.hypot(value - x, line[i + 1] - y) <= radius);
const owner = (x, y) => countries.find(([, rings]) => rings.some(ring => ringContains(ring, x, y)))?.[0];

test("territory follows the Korean government view, then the UN map", () => {
  const korea = countries.find(([code]) => code === "KOR")[1];
  assert.ok(korea.some(ring => near(ring, 131.866, 37.242, .02)), "Dokdo is drawn as part of the Republic of Korea");
  assert.equal(owner(34.1, 45.2), "UKR");
  assert.equal(owner(33.6, 35.25), "CYP");
  assert.equal(owner(45, 9.5), "SOM");
  assert.equal(owner(41.2, 43.0), "GEO");
  for (const code of ["TWN", "HKG", "MAC", "PSX", "SAH", "KOS", "FLK", "GIB"]) {
    assert.ok(countries.some(([area]) => area === code), `${code} stays a separate delivery region`);
  }
});

test("only unassigned areas are neutral and Korea shows the military demarcation line", () => {
  for (const [x, y] of [[121, 23.7], [131.866, 37.242], [127.0, 38.3], [34.1, 45.2], [74, 35.5]]) {
    assert.ok(!neutralRings.some(rings => rings.some(ring => ringContains(ring, x, y))), `${x},${y} is not hatched`);
  }
  assert.ok(specialLines.some(line => near(line, 128.37, 38.62, .05)), "military demarcation line is dashed");
  for (const [x, y] of [[33.59, 46.1], [42.1, 43.2], [28.5, 48.1], [34.0, 35.07]]) {
    assert.ok(![...specialLines, ...ordinaryLines].some(line => near(line, x, y, .02)), `no separating line at ${x},${y}`);
  }
});

const disputeAt = (x, y) => disputedAreas.find(([, rings]) => rings.some(ring => ringContains(ring, x, y)))?.[0];

test("disputed areas list their claimants, while Dokdo and whole regions stay out", () => {
  assert.equal(disputeAt(131.866, 37.242), undefined, "Dokdo is always Korean");
  assert.equal(disputeAt(127.0, 38.3), undefined, "no inter-Korean dispute colour");
  assert.equal(disputeAt(121, 23.7), undefined, "Taiwan keeps its own medal");
  assert.equal(disputeAt(20.9, 42.6), undefined, "Kosovo keeps its own medal");
  assert.deepEqual(disputeAt(34.1, 45.2), ["RUS", "UKR"]);
  assert.deepEqual(disputeAt(35.75, 33.0), ["ISR", "SYR"]);
  assert.ok(disputedAreas.every(([claims]) => claims.length >= 2 && !claims.includes("KOR")));
});

test("a disputed area turns silver or gold only when every claimant has", () => {
  const medals = { RUS: "gold", UKR: "silver", IND: "gold", PAK: "gold", CHN: "bronze", TWN: null };
  const medalOf = code => medals[code];
  assert.equal(disputeMedal(["RUS", "UKR"], medalOf), "silver");
  assert.equal(disputeMedal(["IND", "PAK"], medalOf), "gold");
  assert.equal(disputeMedal(["CHN", "IND"], medalOf), "red");
  assert.equal(disputeMedal(["TWN", "IND"], medalOf), "red");
  assert.equal(disputeMedal(["IND", "XXX"], medalOf), "red", "a claimant with no region never unlocks the colour");
});
