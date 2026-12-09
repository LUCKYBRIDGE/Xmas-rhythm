import test from 'node:test';
import assert from 'node:assert/strict';
import { ARRIVAL_DURATION_MS, arrivalParcels, arrivalLayout, parcelFlight, sleighPose, arrivalChild, createArrivalScene } from '../planning/world/delivery-arrival-scene.mjs';

test('a single gift goes to one pair of hands, and a large cascade stays bounded', () => {
  assert.equal(arrivalParcels(1).length, 1);
  assert.deepEqual(arrivalParcels(2).map(drop => drop.receiver), [0, 1]);
  const drops = arrivalParcels(1500000);
  assert.deepEqual(drops, arrivalParcels(1500000));
  assert.ok(drops.length > 40 && drops.length <= 100);
  assert.equal(drops.filter(drop => drop.receiver !== null).length, 3);
  assert.ok(Math.max(...drops.map(drop => drop.start + drop.duration)) < ARRIVAL_DURATION_MS - 500);
});

test('gifts leave the moving sack and meet children at their hands in each orientation', () => {
  const parcels = arrivalParcels(120000);
  for (const [width, height] of [[320, 380], [740, 300], [920, 520]]) {
    const layout = arrivalLayout(width, height, 3);
    for (const drop of parcels) {
      const end = drop.start + drop.duration;
      const from = parcelFlight(layout, drop, drop.start);
      const origin = sleighPose(layout, drop.start).sack;
      assert.equal(from.x, origin.x);
      assert.equal(from.y, origin.y);
      const to = parcelFlight(layout, drop, end);
      assert.ok(to.x > 0 && to.x < width && to.y > 0 && to.y < height);
      if (drop.receiver !== null) {
        assert.deepEqual({ x: to.x, y: to.y }, arrivalChild(layout, drop, end).hand);
        assert.equal(arrivalChild(layout, drop, ARRIVAL_DURATION_MS).pose, 5);
      }
    }
  }
});

test('peripheral parcels finish inside the projected country when landing sites are available', () => {
  const anchor = {x: .53, y: .59, landings: [{x: .44, y: .51}, {x: .56, y: .67}]};
  const layout = arrivalLayout(700, 330, 3, anchor);
  const destinations = anchor.landings.map(({x, y}) => ({x: x * 700, y: y * 330}));
  for (const drop of arrivalParcels(90000).filter(({receiver}) => receiver === null)) {
    assert.deepEqual(parcelFlight(layout, drop, ARRIVAL_DURATION_MS), destinations[drop.index % 2]);
  }
});

test('static receipt can redraw on resize and stops drawing after dismissal', t => {
  const image = { complete: true, naturalWidth: 512 };
  const art = { sleigh: image, atlas: image, parcels: image };
  let clears = 0;
  const gradient = { addColorStop() {} };
  const ctx = new Proxy({ clearRect() { clears += 1; }, createRadialGradient: () => gradient, createLinearGradient: () => gradient, globalAlpha: 1 }, {
    get(obj, name) { return name in obj ? obj[name] : () => {}; },
  });
  const fakeDocument = { createElement: () => ({ getContext: () => ctx }) };
  t.after(() => { delete globalThis.document; });
  globalThis.document = fakeDocument;
  const canvas = { width: 0, height: 0, getBoundingClientRect: () => ({width: 390, height: 380}), getContext: () => ctx };
  const scene = createArrivalScene(canvas, 100000, art);
  scene.draw(ARRIVAL_DURATION_MS);
  assert.equal(clears, 1);
  scene.draw(ARRIVAL_DURATION_MS);
  assert.equal(clears, 2);
  for (const elapsed of [0, 650, 1450, 2400, 3200]) scene.draw(elapsed);
  assert.equal(clears, 7);
  scene.dispose();
  scene.draw(ARRIVAL_DURATION_MS);
  assert.equal(clears, 7);
});
