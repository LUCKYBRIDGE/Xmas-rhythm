import test from "node:test";
import assert from "node:assert/strict";
import { startArrivalPlayback } from "../planning/world/delivery-arrival-playback.mjs";

function setup(reducedMotion = false) {
  let callback;
  let finishes = 0;
  const frames = [];
  const player = startArrivalPlayback({
    duration: 100, reducedMotion,
    draw: elapsed => frames.push(elapsed),
    onReceive: () => finishes++,
    request: fn => { callback = fn; return 7; },
    cancel: () => { callback = undefined; },
  });
  function tick(time) {
    const fn = callback;
    callback = undefined;
    fn?.(time);
  }
  return { player, frames, tick, finishes: () => finishes, scheduled: () => !!callback };
}

test("natural arrival ends on a persistent receipt and stops scheduling", () => {
  const s = setup();
  s.tick(600);
  s.tick(645);
  s.tick(715);
  assert.equal(s.frames.at(-2), 45);
  assert.equal(s.frames.at(-1), 100);
  assert.equal(s.scheduled(), false);
  s.player.redraw();
  assert.equal(s.frames.at(-1), 100);
  assert.equal(s.finishes(), 1);
});

test("skipping before the first frame and reduced motion draw the same received frame", () => {
  for (const reducedMotion of [false, true]) {
    const s = setup(reducedMotion);
    if (reducedMotion) assert.deepEqual(s.frames, [100]);
    s.player.skip();
    s.player.skip();
    assert.equal(s.frames.at(-1), 100);
    assert.equal(s.finishes(), 1);
    assert.equal(s.scheduled(), false);
  }
});

test("closing during playback cancels redraw and delivery callbacks", () => {
  const s = setup();
  s.tick(10);
  s.player.stop();
  const count = s.frames.length;
  s.tick(200);
  s.player.redraw();
  s.player.skip();
  assert.equal(s.frames.length, count);
  assert.equal(s.finishes(), 0);
  assert.equal(s.scheduled(), false);
});
