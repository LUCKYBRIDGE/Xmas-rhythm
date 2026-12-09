import test from "node:test";
import assert from "node:assert/strict";
import { REGION_FIELDS, regions } from "../planning/world/data/regions.mjs";
import { countries } from "../planning/world/data/world-countries.mjs";
import { compareRegions, regionMetric, SORTS } from "../planning/world/dispatch-regions.mjs";

const rows = regions.map(values => Object.fromEntries(REGION_FIELDS.map((field, index) => [field, values[index]])));
const byIso = Object.fromEntries(rows.map(row => [row.iso3, row]));

test("all 237 UN regions carry Korean names, 2026 population and a map position", () => {
  assert.equal(rows.length, 237);
  assert.equal(new Set(rows.map(row => row.id)).size, 237);
  const shapes = new Set(countries.map(([code]) => code));
  for (const row of rows) {
    assert.ok(row.name && /[가-힣]/.test(row.name), row.iso3);
    assert.ok(row.population > 0 && row.children > 0 && row.children < row.population, row.iso3);
    assert.ok(Math.abs(row.lon) <= 180 && Math.abs(row.lat) <= 90, row.iso3);
    assert.ok(row.code === null || shapes.has(row.code), row.iso3);
  }
  assert.equal(byIso.KOR.children, 6446600);
  assert.equal(byIso.TUV.children, 3632);
  assert.equal(rows.reduce((sum, row) => sum + row.children, 0), 2403157988);
  assert.deepEqual(["TWN", "PRK", "CHN", "XKX"].map(code => byIso[code].name), ["대만", "북한", "중국", "코소보"]);
});

test("every sort keeps regions without a figure at the bottom in both directions", () => {
  for (const key of Object.keys(SORTS)) {
    for (const descending of [true, false]) {
      const sorted = [...rows].sort((a, b) => compareRegions(a, b, { key, descending }));
      if (key === "name") {
        assert.equal(sorted[descending ? 236 : 0].name, "가나");
        continue;
      }
      const firstMissing = sorted.findIndex(row => row[key] === null);
      if (firstMissing >= 0) assert.ok(sorted.slice(firstMissing).every(row => row[key] === null), key);
      const measured = sorted.filter(row => row[key] !== null).map(row => row[key]);
      assert.deepEqual(measured, [...measured].sort((a, b) => descending ? b - a : a - b), key);
    }
  }
  assert.equal(byIso.TWN.gdp, null);
  assert.equal(regionMetric("gdp", null), "자료 없음");
  assert.equal(regionMetric("gdpPerCapita", 36227), "$36,227");
});
