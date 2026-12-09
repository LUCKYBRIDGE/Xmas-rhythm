import { cap, drawGlow, drawSpark, showerSize } from './dispatch-map-effects.mjs';
import { RECEIVER_CUTS, RECEIVER_HANDS, receivingPose } from './dispatch-receive-plan.mjs';

export const ARRIVAL_DURATION_MS = 4200;
const mix = (from, to, t) => from + (to - from) * t;
const unit = t => cap(t, 0, 1);
const ease = t => t * t * (3 - 2 * t);
const fullCircle = 2 * Math.PI;
const sparkColors = ['#ffe3a1', '#d0ffe6', '#ffecc8', '#cde5ff'];
const receiverSlots = [1, 0, 2];

function noise(index) {
  const n = Math.sin(index * 127.1 + 311.7) * 43758.5453;
  return n - Math.floor(n);
}

export function arrivalParcels(amount) {
  const count = Math.min(94, showerSize(amount));
  const children = Math.min(3, count);
  return Array.from({ length: count }, (_, i) => {
    const receiver = i < children ? i : null;
    const seed = noise(i + 1);
    // Three featured parcels can be followed all the way from the sack to the children's hands.
    const start = receiver !== null
      ? (count <= 3 ? 170 : 1270) + i * 240
      : 100 + (i - children) / Math.max(1, count - children - 1) * 2050 + seed * 48;
    return { index: i, receiver, start, duration: receiver !== null ? 1080 : 720 + seed * 340,
      seed, spread: noise(i + 21), height: noise(i + 71), variant: i % 4 };
  });
}

export function arrivalLayout(w, h, count, anchor = { x: .50, y: .565 }) {
  const childSize = Math.min(h * .36, w * .44, 214);
  const gap = childSize * .36;
  const groupCenter = Math.min(w * .68, w - gap * (count - 1) / 2 - childSize * .20);
  const offsets = count === 2 ? [-.5, .5] : [0, -1, 1];
  const children = Array.from({ length: count }, (_, index) => ({
    x: groupCenter + offsets[index] * gap, floor: h * .945 - (index % 2) * childSize * .036,
    slot: receiverSlots[index], size: childSize * (index === 0 ? 1 : .90),
  }));
  return { w, h, children, anchor, sleighSize: Math.min(h * .64, w * .54, 295) };
}

export function sleighPose({ w, h, sleighSize: size }, ms) {
  const glide = ease(unit(ms / 3200));
  const recoil = Math.sin(ms / 100) * Math.sin(unit(ms / 2600) * Math.PI);
  const tilt = mix(-.10, .08, glide) + recoil * .026;
  const x = Math.max(size * .53, w * mix(.23, .36, glide));
  const y = Math.max(size * .35, h * .18) - size * .025 * Math.sin(ms / 420);
  // The visible teal parcel sits at (85%, 81%) in the 1610×977 Santa illustration.
  const lipX = size * .35;
  const lipY = size * (977 / 1610) * .31;
  return { x, y, tilt, size, sack: {
    x: x + Math.cos(tilt) * lipX - Math.sin(tilt) * lipY,
    y: y + Math.sin(tilt) * lipX + Math.cos(tilt) * lipY,
  } };
}

export function arrivalChild(layout, drop, ms) {
  const { x, floor, slot, size } = layout.children[drop.receiver];
  const sinceCatch = ms - drop.start - drop.duration;
  const pose = receivingPose(sinceCatch + 420);
  const cut = RECEIVER_CUTS[pose];
  const [hx, hy] = RECEIVER_HANDS[pose][slot];
  const scale = size / 512;
  const jump = Math.sin(unit((sinceCatch - 160) / 600) * Math.PI) * size * .065;
  const top = floor - 490 * scale - jump;
  const left = x - (cut[slot + 1] - cut[slot]) * scale / 2;
  return { x, floor, slot, size, pose, top, left, cut, scale, sinceCatch,
    hand: { x: left + (hx - cut[slot]) * scale, y: top + hy * scale } };
}

export function parcelFlight(layout, drop, ms) {
  const start = sleighPose(layout, drop.start).sack;
  const ground = layout.anchor.landings?.[drop.index % layout.anchor.landings.length] || {
    x: layout.anchor.x + (drop.spread - .5) * .12,
    y: layout.anchor.y + (drop.height - .5) * .10,
  };
  const end = drop.receiver === null ? { x: layout.w * ground.x, y: layout.h * ground.y }
    : arrivalChild(layout, drop, drop.start + drop.duration).hand;
  const t = unit((ms - drop.start) / drop.duration);
  if (t === 1) return end;
  const q = 1 - t;
  // A parcel tips out of the sack, fans away from its neighbours, then gains downward speed.
  return {
    x: mix(start.x, end.x, t) + q * t * layout.w * (.1 + (drop.spread - .5) * .37),
    y: mix(start.y, end.y, .24 * t + .76 * t * t) - q * t * layout.h * (.025 + drop.seed * .065),
  };
}

function drawSnow(ctx, layout, ms) {
  ctx.save();
  for (let i = 0; i < 36; i++) {
    const x = layout.w * noise(i + 242) + Math.sin(ms / 2250 + i) * 4;
    const y = ((noise(i + 322) + ms / (16000 + i * 200)) % 1) * layout.h;
    ctx.fillStyle = i % 5 === 0 ? '#ffe6ab' : '#e8f5fd';
    ctx.globalAlpha = .23 + noise(i + 181) * .36;
    if (i % 5 === 0) drawSpark(ctx, x, y, 1.8 + noise(i) * 1.6);
    else ctx.fillRect(x, y, 1.3, 1.3);
  }
  ctx.restore();
}

function drawSanta(ctx, layout, sleigh, ms) {
  const { x, y, size, tilt, sack } = sleighPose(layout, ms);
  drawGlow(ctx, x, y + size * .09, size * .50, '#f7c379', .23);
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(tilt);
  if (sleigh.complete && sleigh.naturalWidth) {
    const height = size * 977 / 1610;
    ctx.drawImage(sleigh, -size / 2, -height / 2, size, height);
  }
  ctx.restore();
  const pulse = Math.sin(unit(ms / 2550) * Math.PI);
  if (pulse > .01) {
    drawGlow(ctx, sack.x, sack.y, size * .14, '#ffe1a5', pulse * .68);
    ctx.fillStyle = '#fff1bc';
    drawSpark(ctx, sack.x, sack.y, size * (.012 + .01 * pulse));
  }
}

function drawParcelArt(ctx, atlas, x, y, size, angle, variant) {
  if (!atlas.complete || !atlas.naturalWidth) return;
  const cell = atlas.naturalWidth / 2;
  // Transparent padding separates the four hand-painted boxes in the atlas.
  const side = size * 1.45;
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(angle);
  ctx.drawImage(atlas, variant % 2 * cell, Math.floor(variant / 2) * cell, cell, cell,
    -side / 2, -side / 2, side, side);
  ctx.restore();
}

function drawChildren(ctx, layout, atlas, parcels, featured, ms) {
  for (const drop of featured) {
    const child = arrivalChild(layout, drop, ms);
    const { cut, slot, size, pose, left, top, scale, hand, floor, x, sinceCatch } = child;
    ctx.save();
    ctx.translate(x, floor);
    ctx.scale(1, .22);
    drawGlow(ctx, 0, 0, size * .28, '#ffcc85', .62);
    ctx.restore();
    if (atlas.complete && atlas.naturalWidth) {
      const sourceWidth = cut[slot + 1] - cut[slot];
      ctx.drawImage(atlas, (pose % 3) * 512 + cut[slot], Math.floor(pose / 3) * 512,
        sourceWidth, 512, left, top, sourceWidth * scale, size);
    }
    if (sinceCatch >= 0) {
      drawGlow(ctx, hand.x, hand.y, size * .18, '#ffdc95', .46);
      drawParcelArt(ctx, parcels, hand.x, hand.y, size * .18, -.06, drop.variant);
      ctx.fillStyle = '#ffeeb1';
      drawSpark(ctx, hand.x + size * .08, hand.y - size * .07, size * .032);
    }
  }
}

function drawParcel(ctx, layout, parcels, drop, ms) {
  const age = ms - drop.start;
  if (age < 0) return;
  const point = parcelFlight(layout, drop, ms);
  const t = unit(age / drop.duration);
  if (t === 1) {
    if (drop.receiver === null) drawImpact(ctx, point, drop, age - drop.duration, layout);
    return;
  }
  const scale = Math.min(layout.w, layout.h);
  const size = drop.receiver !== null ? layout.children[drop.receiver].size * .18
    : Math.max(5, scale * (.019 + drop.seed * .028));
  const previous = parcelFlight(layout, drop, ms - 72);
  const color = sparkColors[drop.variant];
  ctx.save();
  ctx.globalAlpha = unit(age / 100);
  ctx.strokeStyle = color;
  ctx.lineWidth = Math.max(1.1, size * .1);
  ctx.lineCap = 'round';
  ctx.globalAlpha *= .55;
  ctx.beginPath();
  ctx.moveTo(previous.x, previous.y);
  ctx.lineTo(point.x, point.y);
  ctx.stroke();
  ctx.globalAlpha = unit(age / 65);
  drawParcelArt(ctx, parcels, point.x, point.y, size * (.5 + .5 * unit(t * 5)),
    (drop.seed - .5) * Math.sin(t * Math.PI) * 2.5 + Math.sin(t * 9 + drop.seed) * .31, drop.variant);
  ctx.restore();
}

function drawImpact(ctx, point, drop, elapsed, layout) {
  const life = unit(elapsed / 460);
  const size = Math.min(layout.w, layout.h) * (.022 + .04 * drop.seed);
  ctx.save();
  if (life < 1) {
    ctx.globalAlpha = 1 - life;
    ctx.fillStyle = sparkColors[drop.variant];
    for (let i = 0; i < 4; i++) {
      const angle = fullCircle * (i / 4 + drop.seed);
      const reach = life * size;
      drawSpark(ctx, point.x + Math.cos(angle) * reach, point.y + Math.sin(angle) * reach * .7,
        (1 - life) * 2.7 + .7);
    }
  }
  if (drop.seed < .31) {
    ctx.fillStyle = '#ffdc92';
    ctx.globalAlpha = Math.min(1, elapsed / 150) * .85;
    drawSpark(ctx, point.x, point.y, 1.6 + drop.height * 2);
  }
  ctx.restore();
}

function loadArt(imageFactory) {
  const images = ['arrival-santa.webp', 'gift-receivers.webp', 'arrival-parcels.webp'].map(name => {
    const image = imageFactory();
    image.src = new URL('./art/' + name, import.meta.url).href;
    return image;
  });
  const [sleigh, atlas, parcels] = images;
  return { sleigh, atlas, parcels, ready: Promise.all(images.map(image => image.decode())) };
}

let sharedArt;
export function arrivalArt() {
  sharedArt ??= loadArt(() => new Image());
  return sharedArt;
}

export function createArrivalScene(canvas, amount, art = arrivalArt()) {
  const ctx = canvas.getContext('2d');
  const drops = arrivalParcels(amount);
  const featured = drops.filter(drop => drop.receiver !== null);
  const { sleigh, atlas, parcels } = art;
  let disposed = false;

  function draw(elapsedMs, anchor) {
    if (!ctx || disposed) return;
    const lastTime = cap(elapsedMs, 0, ARRIVAL_DURATION_MS);
    const { width, height } = canvas.getBoundingClientRect();
    if (width <= 0 || height <= 0) return;
    const density = Math.min(globalThis.devicePixelRatio || 1, 2);
    const pixelsWide = Math.round(width * density), pixelsHigh = Math.round(height * density);
    if (canvas.width !== pixelsWide) canvas.width = pixelsWide;
    if (canvas.height !== pixelsHigh) canvas.height = pixelsHigh;
    ctx.setTransform(density, 0, 0, density, 0, 0);
    ctx.clearRect(0, 0, width, height);
    const layout = arrivalLayout(width, height, featured.length, anchor);
    drawSnow(ctx, layout, lastTime);
    drawSanta(ctx, layout, sleigh, lastTime);
    for (const drop of drops) {
      if (drop.receiver === null) drawParcel(ctx, layout, parcels, drop, lastTime);
    }
    drawChildren(ctx, layout, atlas, parcels, featured, lastTime);
    for (const drop of featured) drawParcel(ctx, layout, parcels, drop, lastTime);
  }
  return { draw, dispose() { disposed = true; } };
}
