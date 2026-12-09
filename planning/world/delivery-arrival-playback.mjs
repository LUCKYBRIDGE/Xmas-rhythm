// Drawing, skipping and resizing only sample a visual timeline. The delivery was already committed.
export function startArrivalPlayback({
  duration, reducedMotion, draw, onReceive,
  request = requestAnimationFrame, cancel = cancelAnimationFrame,
}) {
  let firstFrame;
  let elapsed = 0;
  let frame;
  let stopped = false;
  let received = false;

  function redraw() {
    if (!stopped) draw(elapsed);
  }

  function skip() {
    if (stopped || received) return;
    if (frame !== undefined) cancel(frame);
    elapsed = duration;
    received = true;
    redraw();
    onReceive();
  }

  function advance(time) {
    frame = undefined;
    if (stopped || received) return;
    firstFrame ??= time;
    elapsed = Math.min(time - firstFrame, duration);
    if (elapsed === duration) return skip();
    redraw();
    frame = request(advance);
  }

  if (reducedMotion) skip();
  else {
    redraw();
    frame = request(advance);
  }

  return {
    skip, redraw,
    stop() {
      stopped = true;
      if (frame !== undefined) cancel(frame);
    },
  };
}
