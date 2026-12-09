import test from 'node:test';
import assert from 'node:assert/strict';
import { regions } from '../planning/world/data/regions.mjs';
import { arrivalCamera, drawArrivalMap } from '../planning/world/delivery-arrival-map.mjs';

test('all destinations have a finite closeup in portrait and landscape', () => {
  for (const [id] of regions) {
    for (const [width, height] of [[321, 430], [850, 244]]) {
      const view = arrivalCamera(id, width, height);
      assert.ok(view.scale > 0 && Number.isFinite(view.x + view.y + view.scale), id);
      assert.ok(view.aim.x >= 0 && view.aim.x <= 1 && view.aim.y >= 0 && view.aim.y <= 1, id);
    }
  }
});

test('ocean and overseas destinations frame local geography', () => {
  for (const [id, lon, lat, tolerance] of [
    ['242', 178, -17, 3], ['798', 179.19, -8.52, .08], ['336', 12.453, 41.903, .04],
    ['840', -98, 38, 12], ['254', -53.1, 3.9, .05], ['250', 2.5, 46, 5],
  ]) {
    const camera = arrivalCamera(id, 640, 400);
    const center = camera.center;
    assert.ok(Math.abs(center.lon - lon) < tolerance && Math.abs(center.lat - lat) < tolerance,
      id + ' ' + JSON.stringify(center));
  }
  assert.equal(arrivalCamera('254', 640, 400).pin, true);
  assert.equal(arrivalCamera('410', 640, 400).pin, false);
  assert.equal(arrivalCamera('unknown', 640, 400), null);
});

test('Vatican territory is large enough to read on the arrival map', () => {
  for (const [width, height] of [[302, 366], [818, 510]]) {
    const { bounds, scale, aspect } = arrivalCamera('336', width, height);
    assert.ok((bounds.maxX - bounds.minX) * scale * aspect >= Math.min(width, height) * .25);
  }
});

test('map redraw uses capped resolution and returns a land anchor for rain', () => {
  class Path {
    moveTo() {} lineTo() {} closePath() {}
  }
  const previousPath = globalThis.Path2D;
  globalThis.Path2D = Path;
  const gradient = { addColorStop() {} };
  const ctx = new Proxy({ createRadialGradient: () => gradient, createLinearGradient: () => gradient,
    isPointInPath: () => true }, { get: (obj, key) => obj[key] ?? (() => {}) });
  const canvas = { getContext: () => ctx, getBoundingClientRect: () => ({ width: 540, height: 360 }) };
  try {
    for (const id of ['410', '798', '254', '242']) {
      const point = drawArrivalMap(canvas, id, 'bronze', 3);
      assert.ok(point.x > .08 && point.x < .92 && point.y > .1 && point.y < .92, id);
      assert.deepEqual([canvas.width, canvas.height], [1080, 720]);
    }
  } finally {
    globalThis.Path2D = previousPath;
  }
});
