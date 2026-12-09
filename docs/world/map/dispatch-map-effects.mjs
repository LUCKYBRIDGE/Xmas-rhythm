import { deliveryStyle } from './dispatch-rules.mjs';

export const COLORS = {
  ocean: '#0d2036',
  landTop: '#385763',
  landBottom: '#1a354a',
  landLine: '#abcac57a',
  grid: '#e1c99825',
  gold: '#ffd385',
  ivory: '#fff5d9',
  teal: '#94e1c3',
};

export const TIMING = { approach: 720, drop: 1560, receive: 3090, arrival: 3650, finish: 5650 };

export function dispatchPhase(elapsed) {
  if (elapsed >= TIMING.arrival) return 'arrival';
  if (elapsed >= TIMING.receive) return 'receive';
  if (elapsed >= TIMING.drop) return 'drop';
  return 'flight';
}

export const cap = (value, min, max) => Math.min(max, Math.max(min, value));
const mix = (from, to, progress) => from + (to - from) * progress;
const fullCircle = Math.PI * 2;
const giftPalettes = [
  ['#f46c78', '#bc3151', '#701936', '#ffe197'],
  ['#84dfbc', '#3b9a84', '#205553', '#fff3bd'],
  ['#ffdf8e', '#d59045', '#a25635', '#fff5d5'],
  ['#a6c9ff', '#577eb6', '#343979', '#e4f1ff'],
];
const FALL_LAYERS = [
  { size: .63, alpha: .66, height: .24 },
  { size: .83, alpha: .88, height: .37 },
  { size: 1, alpha: 1, height: .49 },
];

const showers = {
  small: { ribbon: '#ffb371', edge: '#ffe8b7', trail: .23 },
  medium: { ribbon: '#ec8ca1', edge: '#ffdd9b', trail: .34 },
  large: { ribbon: '#92e8c2', edge: '#fff0b3', trail: .51 },
};

const fireworks = {
  ten: { bursts: 1, palette: ['#ffd98a', '#fff3c4', '#f6a56c'] },
  half: { bursts: 4, palette: ['#f2f6ff', '#a6ead4', '#c7d2e6', '#fff3c4'] },
  complete: { bursts: 6, palette: ['#ffe08a', '#ff9a9a', '#a6ead4', '#fff3c4', '#9ec5ff'], confetti: 42 },
};

const celebrations = {
  first: { color: COLORS.gold, rings: 1, sparks: 3, radius: 31, village: 1 },
  ten: { color: '#ffe69b', rings: 2, sparks: 7, radius: 43, village: 3 },
  half: { color: '#a4f0ce', rings: 1, sparks: 10, radius: 55, village: 3, aurora: true },
  complete: { color: '#fff0ba', contrast: '#e78a8e', rings: 3, sparks: 16, radius: 70, village: 5, aurora: true },
};

export function drawGlow(context, x, y, size, color, strength) {
  const glow = context.createRadialGradient(x, y, 1, x, y, size);
  glow.addColorStop(0, color);
  glow.addColorStop(1, 'transparent');
  context.save();
  context.globalAlpha *= strength;
  context.fillStyle = glow;
  context.fillRect(x - size, y - size, size * 2, size * 2);
  context.restore();
}

export function circle(context, { x, y }, radius) {
  context.beginPath();
  context.arc(x, y, radius, 0, fullCircle);
}

export function drawSpark(context, x, y, size) {
  context.beginPath();
  for (let index = 0; index < 8; index += 1) {
    const angle = index * Math.PI / 4;
    const length = index % 2 ? size * 0.29 : size;
    const nextX = x + Math.cos(angle) * length;
    const nextY = y + Math.sin(angle) * length;
    if (index === 0) context.moveTo(nextX, nextY);
    else context.lineTo(nextX, nextY);
  }
  context.closePath();
  context.fill();
}

export function drawHouse(context, x, y, size, lit, complete = false) {
  context.save();
  context.translate(x, y);
  context.scale(size, size);
  context.fillStyle = lit ? '#763b48' : '#414960';
  context.fillRect(-.34, -.05, .68, .53);
  context.beginPath();
  context.moveTo(-.51, .01);
  context.lineTo(0, -.47);
  context.lineTo(.51, .01);
  context.closePath();
  context.fillStyle = lit ? '#bc6661' : '#78889c';
  context.fill();
  context.strokeStyle = complete ? '#e5f5dd' : '#fff0cc';
  context.lineWidth = .10;
  context.lineJoin = 'round';
  context.beginPath();
  context.moveTo(-.48, -.03);
  context.lineTo(0, -.46);
  context.lineTo(.48, -.03);
  context.stroke();
  context.fillStyle = lit ? '#ffe8a9' : '#99b0c5';
  context.fillRect(-.21, .10, .16, .18);
  context.fillRect(.06, .10, .16, .18);
  context.restore();
}

// Visible gifts grow with the amount sent: single gifts stay countable, huge deliveries become a barrage.
const SHOWER_SCALE = [[0, 1], [1, 8], [2, 14], [3, 22], [4, 40], [5, 90], [5.7, 180], [6.5, 220]];

export function showerSize(amount) {
  if (!(amount > 0)) return 0;
  if (amount <= 6) return Math.floor(amount);
  const level = Math.log10(amount);
  const upper = SHOWER_SCALE.findIndex(([at]) => at >= level);
  if (upper < 0) return SHOWER_SCALE.at(-1)[1];
  const [fromLevel, fromCount] = SHOWER_SCALE[upper - 1];
  const [toLevel, toCount] = SHOWER_SCALE[upper];
  return Math.round(mix(fromCount, toCount, (level - fromLevel) / (toLevel - fromLevel)));
}

// 0 for a single gift, 1 for half a million or more. Drives the barrage, the shake and the flashes.
export function showerIntensity(amount) {
  return cap(Math.log10(Math.max(1, amount)) / 5.7, 0, 1);
}

export function deliveryShower(amount) {
  const style = deliveryStyle(amount);
  const count = showerSize(amount);
  const intensity = showerIntensity(amount);
  const tier = { ...showers[style.id], id: style.id, count, intensity };
  const drops = Array.from({ length: count }, (_, index) => {
    const depth = index % 5 === 3 ? 2 : index % 2;
    const seed = scatter(index + 7);
    return {
      depth, seed,
      delay: count <= 2 ? index * 210 : (index % 3) * 217 + seed * 180,
      angle: index * 2.39996323,
      duration: 560 + depth * 60 + scatter(index + 91) * 110 - intensity * 140,
      variant: index % giftPalettes.length,
      // In a barrage part of the gifts rain straight from the sky instead of the sleigh.
      sky: intensity > .7 && index % 3 === 1,
    };
  });
  return { tier, drops };
}

function scatter(seed) {
  const value = Math.sin(seed * 43.7971) * 9187.313;
  return value - Math.floor(value);
}

function trajectory(start, end, height) {
  const lift = cap(Math.hypot(end.x - start.x, end.y - start.y) * .34, 25, 116);
  const peak = cap(Math.min(start.y, end.y) - lift, 23, height - 22);
  return progress => {
    const reverse = 1 - progress;
    return {
      x: mix(start.x, end.x, progress),
      y: reverse ** 3 * start.y + 3 * reverse ** 2 * progress * peak
        + 3 * reverse * progress ** 2 * peak + progress ** 3 * end.y,
    };
  };
}

function drawRibbon(context, curve, from, to, { id, ribbon, edge }) {
  const wide = id === 'large';
  const head = curve(to);
  const tail = curve(from);
  const ink = context.createLinearGradient(tail.x, tail.y, head.x, head.y);
  ink.addColorStop(0, 'transparent');
  ink.addColorStop(.56, ribbon);
  ink.addColorStop(1, edge);
  context.save();
  context.beginPath();
  context.moveTo(tail.x, tail.y);
  for (let index = 1; index <= 28; index += 1) {
    const point = curve(mix(from, to, index / 28));
    context.lineTo(point.x, point.y);
  }
  context.strokeStyle = ink;
  context.shadowColor = ribbon;
  context.shadowBlur = wide ? 19 : 11;
  context.lineWidth = wide ? 3.8 : 2;
  context.stroke();
  context.shadowBlur = 0;
  context.fillStyle = edge;
  for (let index = 1; index <= (wide ? 12 : 5); index += 1) {
    const clock = Math.max(0, to - index * .027);
    const point = curve(clock);
    drawSpark(context, point.x, point.y + Math.sin(index * 2.17) * (index + 1), 2.6 - index * .13);
  }
  context.restore();
}

function drawSleigh(context, sprite, position, previous, width, opacity) {
  const size = cap(width * .147, 53, 132);
  const slope = Math.atan2(position.y - previous.y, Math.abs(position.x - previous.x) + .001);
  context.save();
  context.translate(position.x, position.y - 3);
  context.rotate(cap(slope * .36, -.27, .27));
  context.globalAlpha = opacity;
  if (sprite.complete && sprite.naturalWidth) {
    context.shadowColor = '#ffc367ad';
    context.shadowBlur = 15;
    context.drawImage(sprite, -size / 2, -size * .69, size, size);
  } else {
    context.fillStyle = COLORS.gold;
    drawSpark(context, 0, -5, 9);
  }
  context.restore();
}

let giftSprites;

function polygon(context, fillStyle, points) {
  context.fillStyle = fillStyle;
  context.beginPath();
  context.moveTo(...points[0]);
  for (const point of points.slice(1)) context.lineTo(...point);
  context.closePath();
  context.fill();
}

function makeGiftSprite([lid, face, side, ribbon]) {
  const stamp = document.createElement('canvas');
  stamp.width = stamp.height = 128;
  const ctx = stamp.getContext('2d');
  ctx.translate(64, 64);
  ctx.scale(78, 78);
  ctx.shadowColor = lid;
  ctx.shadowBlur = 13;
  polygon(ctx, face, [[-.48, -.25], [.22, -.25], [.22, .42], [-.48, .34]]);
  ctx.shadowBlur = 0;
  polygon(ctx, side, [[.22, -.25], [.52, -.38], [.52, .25], [.22, .42]]);
  polygon(ctx, lid, [[-.55, -.30], [-.20, -.48], [.57, -.43], [.24, -.24]]);
  polygon(ctx, lid, [[-.55, -.30], [.24, -.24], [.24, -.12], [-.55, -.18]]);
  polygon(ctx, face, [[.24, -.24], [.57, -.43], [.57, -.32], [.24, -.12]]);
  polygon(ctx, ribbon, [[-.21, -.29], [.10, -.47], [.23, -.46], [-.07, -.28], [-.07, .39], [-.21, .37]]);
  polygon(ctx, ribbon, [[-.48, .035], [.22, .107], [.52, -.063], [.52, .040], [.22, .21], [-.48, .137]]);
  ctx.strokeStyle = ribbon;
  ctx.lineWidth = .074;
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(-.02, -.39);
  ctx.bezierCurveTo(-.07, -.62, -.43, -.72, -.36, -.52);
  ctx.bezierCurveTo(-.32, -.46, -.18, -.41, -.02, -.39);
  ctx.bezierCurveTo(.09, -.65, .39, -.64, .32, -.49);
  ctx.bezierCurveTo(.29, -.43, .16, -.40, -.02, -.39);
  ctx.lineTo(.28, -.29);
  ctx.moveTo(-.02, -.39);
  ctx.lineTo(-.35, -.34);
  ctx.stroke();
  return stamp;
}

function drawGift(context, x, y, size, spin, variant) {
  giftSprites ??= giftPalettes.map(makeGiftSprite);
  context.save();
  context.translate(x, y);
  context.rotate(spin);
  context.drawImage(giftSprites[variant], -size * .8, -size * .8, size * 1.6, size * 1.6);
  context.restore();
}

function drawDropImpact(context, x, y, elapsed, color, intensity = 0) {
  const life = 350 + intensity * 250;
  const progress = cap(elapsed / life, 0, 1);
  if (progress >= 1) return;
  const radius = 2 + progress * (16 + intensity * 22);
  context.save();
  if (progress < .3) drawGlow(context, x, y, 10 + intensity * 26, '#fff1c2', (1 - progress / .3) * (.5 + intensity * .5));
  context.globalAlpha = (1 - progress) * (.85 - intensity * .3);
  context.strokeStyle = color;
  context.lineWidth = 1 + intensity * .8;
  context.beginPath();
  context.ellipse(x, y, radius, radius * .55, 0, 0, fullCircle);
  context.stroke();
  context.fillStyle = COLORS.ivory;
  const bits = 2 + Math.round(intensity * 4);
  for (let index = 0; index < bits; index += 1) {
    const angle = -Math.PI * (.15 + .7 * index / Math.max(1, bits - 1));
    drawSpark(context, x + Math.cos(angle) * radius * .9, y + Math.sin(angle) * radius * .9 - progress * 6, 2.6 * (1 - progress));
  }
  context.restore();
}

function drawLandingLight(context, x, y, elapsed, seed) {
  // Each landed gift leaves a warm window light until the scene ends.
  const rise = cap(elapsed / 260, 0, 1);
  const flicker = .82 + .18 * Math.sin(elapsed * .011 + seed * 9);
  context.save();
  context.globalAlpha *= rise * flicker;
  drawGlow(context, x, y, 9, '#ffd98f', .85);
  context.fillStyle = '#fff4cf';
  circle(context, { x, y }, 1.6);
  context.fill();
  context.restore();
}

function drawGiftTail(context, x, y, tailX, tailY, color, alpha, width) {
  const ink = context.createLinearGradient(tailX, tailY, x, y);
  ink.addColorStop(0, 'transparent');
  ink.addColorStop(.52, color);
  ink.addColorStop(1, '#fff0c5');
  context.save();
  context.globalAlpha *= alpha;
  context.strokeStyle = ink;
  context.lineWidth = width;
  context.lineCap = 'round';
  context.beginPath();
  context.moveTo(tailX, tailY);
  context.lineTo(x, y);
  context.stroke();
  context.restore();
}

const SWEEP = TIMING.receive - TIMING.drop;

// The sleigh crosses the destination from west to east during the drop phase.
function sweepPath(span, viewport) {
  const pad = Math.max(span.width * .12, 26);
  const y = cap(span.top - Math.max(viewport.height * .1, 34), 30, viewport.height * .42);
  const left = span.left - pad;
  const width = span.width + pad * 2;
  return {
    left, width, pad,
    at: time => {
      const t = time / SWEEP;
      return { x: left + width * t, y: y - Math.sin(Math.min(t, 1.2) * Math.PI * 1.6) * 6 - Math.max(0, t - 1) * viewport.height * .9 };
    },
    releaseFor: x => cap((x - left) / width, 0, 1) * SWEEP,
  };
}

function drawGroundShadow(context, x, y, size, strength) {
  context.save();
  context.globalAlpha *= strength * .55;
  context.fillStyle = '#05060f';
  context.beginPath();
  context.ellipse(x, y + size * .25, size * .75, size * .26, 0, 0, fullCircle);
  context.fill();
  context.restore();
}

function drawTossedGift(context, drop, age, landing, release, viewport, flight) {
  const { angle, duration, depth, seed, variant } = drop;
  const layer = FALL_LAYERS[depth];
  const size = cap(Math.min(viewport.width, viewport.height) * .034, 9, 19) * layer.size * (.85 + seed * .25);
  if (age >= duration) {
    const after = age - duration;
    drawDropImpact(context, landing.x, landing.y, after, flight.tier.edge, flight.tier.intensity);
    // Only some landings keep a window light, so a barrage does not leave a regular grid of dots.
    if (seed < .36 || flight.drops.length < 30) drawLandingLight(context, landing.x, landing.y, after, seed);
    if (after < 520) {
      // Land with a small squash and hop, then settle into the light.
      const hop = after < 260 ? Math.sin(after / 260 * Math.PI) * size * .55 : 0;
      const squash = after < 90 ? 1 - .3 * Math.sin(after / 90 * Math.PI) : 1;
      context.save();
      context.globalAlpha *= cap((520 - after) / 200, 0, 1);
      drawGroundShadow(context, landing.x, landing.y, size, 1);
      context.translate(landing.x, landing.y - size * .35 - hop);
      context.scale(1 + (1 - squash) * .6, squash);
      drawGift(context, 0, 0, size, Math.sin(angle) * .12, variant);
      context.restore();
    }
    return;
  }
  const progress = age / duration;
  const travel = 1 - (1 - progress) ** 1.6;
  const arc = Math.sin(progress * Math.PI) * (14 + seed * 18) * layer.size;
  const x = mix(release.x, landing.x, travel);
  const y = mix(release.y, landing.y - size * .35, progress ** 1.75) - arc;
  drawGroundShadow(context, landing.x, landing.y, size * (.4 + .6 * progress), progress);
  context.save();
  context.globalAlpha *= layer.alpha * cap(progress * 6, 0, 1);
  const behind = Math.max(0, progress - .16);
  const tailX = mix(release.x, landing.x, 1 - (1 - behind) ** 1.6);
  const tailY = mix(release.y, landing.y - size * .35, behind ** 1.75) - Math.sin(behind * Math.PI) * (14 + seed * 18) * layer.size;
  drawGiftTail(context, x, y, tailX, tailY, giftPalettes[variant][3], .75, 1 + layer.size * 1.6);
  drawGift(context, x, y, size * (1.15 - .15 * progress), Math.cos(angle) * .5 * (1 - progress) + Math.sin(age * .012 + seed * 6) * .18, variant);
  context.restore();
}

function drawDrops(context, flight, elapsed, viewport, projectLanding, path) {
  context.save();
  context.globalAlpha *= cap((TIMING.finish - elapsed) / 700, 0, 1);
  const drops = flight.drops.map(drop => {
    const landing = projectLanding(drop.landing);
    const release = path && !drop.sky ? path.releaseFor(landing.x) + (drop.seed - .5) * 120
      : drop.sky ? drop.seed * SWEEP * .9 : drop.delay;
    drop.landedAt = Math.max(0, release) + drop.duration;
    return { drop, landing, release: Math.max(0, release) };
  });
  for (let depth = 0; depth < FALL_LAYERS.length; depth += 1) {
    for (const { drop, landing, release } of drops) {
      const age = elapsed - TIMING.drop - release;
      if (drop.depth !== depth || age < 0) continue;
      const from = path && !drop.sky ? path.at(release)
        : { x: landing.x + (drop.seed - .5) * 90, y: -20 - drop.seed * viewport.height * .2 };
      drawTossedGift(context, drop, age, landing, { x: from.x, y: from.y + 10 }, viewport, flight);
    }
  }
  context.restore();
}

function drawSweepTrail(context, path, time, tier) {
  context.save();
  context.fillStyle = tier.edge;
  for (let index = 1; index <= 16; index += 1) {
    const back = time - index * 45;
    if (back < 0) break;
    const point = path.at(back);
    context.globalAlpha = (1 - index / 17) * .8;
    drawSpark(context, point.x - 6, point.y + 4 + Math.sin(index * 1.9) * 4, 3.2 - index * .14);
  }
  const head = path.at(time);
  const tail = path.at(Math.max(0, time - 520));
  const ink = context.createLinearGradient(tail.x, tail.y, head.x, head.y);
  ink.addColorStop(0, 'transparent');
  ink.addColorStop(1, tier.ribbon);
  context.globalAlpha = .7;
  context.strokeStyle = ink;
  context.lineWidth = tier.id === 'large' ? 3.4 : 2;
  context.shadowColor = tier.ribbon;
  context.shadowBlur = 12;
  context.beginPath();
  for (let step = 0; step <= 20; step += 1) {
    const point = path.at(Math.max(0, time - 520) + Math.min(520, time) * step / 20);
    if (step === 0) context.moveTo(point.x, point.y + 4);
    else context.lineTo(point.x, point.y + 4);
  }
  context.stroke();
  context.restore();
}

function drawSkyRibbon(context, viewport, target, tint) {
  const { width, height } = viewport;
  const pivot = cap(target.x, width * .28, width * .72);
  const glow = context.createLinearGradient(0, 0, width, height * .36);
  glow.addColorStop(0, 'transparent');
  glow.addColorStop(.25, tint);
  glow.addColorStop(.53, '#ffdd97');
  glow.addColorStop(.79, '#9af0cb');
  glow.addColorStop(1, 'transparent');
  context.strokeStyle = glow;
  context.lineCap = 'round';
  for (let band = 3; band >= 0; band -= 1) {
    const y = height * (.10 + band * .026);
    context.save();
    context.globalAlpha *= .6 / (1 + band * .47);
    context.lineWidth = band === 0 ? 2.4 : band * 12;
    context.beginPath();
    context.moveTo(-15, y + height * .13);
    context.bezierCurveTo(width * .27, y + height * .08, pivot, y - height * .31, width + 15, y + height * .21);
    context.stroke();
    context.restore();
  }
}

function drawGlitter(context, elapsed, viewport, target, count, color) {
  const { width, height } = viewport;
  const span = width * .7;
  const center = cap(target.x, span / 2, width - span / 2);
  context.fillStyle = color;
  for (let index = 0; index < count; index += 1) {
    const pace = .55 + scatter(index + count) * .8;
    const fall = (scatter(index + 54) + elapsed * .00034 * pace) % 1;
    const sway = Math.sin(elapsed * .0021 * pace + index) * 7;
    const x = center + span * (((index * .618 + .05) % 1) - .5) + sway;
    const twinkle = .35 + .65 * Math.abs(Math.sin(elapsed * .0055 * pace + index * 1.7));
    context.save();
    context.globalAlpha *= twinkle;
    drawSpark(context, x, fall * height, 1.8 + scatter(index + 3) * 2.6);
    context.restore();
  }
}

function drawShowerSky(context, flight, elapsed, viewport, target) {
  if (flight.tier.count <= 2) return;
  const shine = cap((elapsed - TIMING.drop + 460) / 580, 0, 1) * cap((TIMING.arrival + 290 - elapsed) / 370, 0, 1);
  if (shine <= 0) return;
  const { width, height } = viewport;
  const large = flight.tier.id === 'large';
  context.save();
  context.globalAlpha *= shine * (large ? .79 : .57);
  context.fillStyle = '#160c32';
  context.save();
  context.globalAlpha *= .38;
  context.fillRect(0, 0, width, height);
  context.restore();
  drawGlow(context, width * .47, height * .08, Math.max(width * .58, 2), '#d8ab69', .40);
  drawGlow(context, width * .84, height * .23, Math.max(width * .49, 2), '#62d3b6', .26);
  drawSkyRibbon(context, viewport, target, large ? '#78cbbe' : '#ef9ca7');
  context.globalAlpha *= large ? .95 : .7;
  drawGlitter(context, elapsed, viewport, target, large ? 40 : 18, '#ffe3a3');
  context.restore();
}

function drawAuroraArcs(context, target, reach, color) {
  const gradient = context.createLinearGradient(target.x - reach, target.y, target.x + reach, target.y);
  gradient.addColorStop(0, 'transparent');
  gradient.addColorStop(.42, color);
  gradient.addColorStop(.66, '#9dc7e8');
  gradient.addColorStop(1, 'transparent');
  context.strokeStyle = gradient;
  context.lineWidth = 2;
  for (let index = 0; index < 2; index += 1) {
    const y = target.y - 10 - index * 7;
    context.beginPath();
    context.moveTo(target.x - reach, y);
    context.bezierCurveTo(target.x - reach * .46, y - 28, target.x + reach * .68, y + 19, target.x + reach, y - 12);
    context.stroke();
  }
}

function drawVillage(context, target, village, complete) {
  for (let index = 0; index < village; index += 1) {
    const offset = index - (village - 1) / 2;
    const x = target.x + offset * 18;
    const y = target.y - 15 - Math.abs(offset) * 3;
    drawGlow(context, x, y, 18, COLORS.gold, .65);
    drawHouse(context, x, y, offset === 0 ? 14 : 10, true, complete);
  }
}

function drawFireworks(context, position, elapsed, design, spread) {
  const { bursts, palette } = design;
  for (let burst = 0; burst < bursts; burst += 1) {
    const age = elapsed - burst * 240;
    const life = 1300;
    if (age < 0 || age > life) continue;
    const time = age / life;
    const angle = burst * 2.4 + .6;
    const center = {
      x: position.x + (burst ? Math.cos(angle) * (48 + burst * 10) * spread : 0),
      y: position.y - (40 + scatter(burst + 5) * 46) * spread,
    };
    const color = palette[burst % palette.length];
    if (time < .18) drawGlow(context, center.x, center.y, 30 * spread, color, 1 - time / .18);
    const sparks = 20;
    context.save();
    context.globalAlpha *= (1 - time) ** 1.3;
    context.lineCap = 'round';
    for (let index = 0; index < sparks; index += 1) {
      const heading = index * fullCircle / sparks + scatter(index + burst * 31) * .3;
      const speed = (48 + scatter(index * 7 + burst) * 32) * spread;
      const travel = speed * (1 - (1 - time) ** 3);
      const drop = 24 * time * time * spread;
      const x = center.x + Math.cos(heading) * travel;
      const y = center.y + Math.sin(heading) * travel + drop;
      const back = speed * .16 * (1 - time);
      context.strokeStyle = palette[(index + burst) % palette.length];
      context.lineWidth = 2.1;
      context.beginPath();
      context.moveTo(x - Math.cos(heading) * back, y - Math.sin(heading) * back);
      context.lineTo(x, y);
      context.stroke();
      if (index % 4 === 0) {
        context.fillStyle = COLORS.ivory;
        drawSpark(context, x, y, 2.4);
      }
    }
    context.restore();
  }
}

function drawConfetti(context, position, elapsed, design, spread, viewport) {
  const progress = cap(elapsed / 2000, 0, 1);
  context.save();
  context.globalAlpha *= cap((1 - progress) * 3, 0, 1);
  for (let index = 0; index < design.confetti; index += 1) {
    const lane = scatter(index + 11) - .5;
    const x = position.x + lane * 220 * spread + Math.sin(elapsed * .004 + index) * 9;
    const y = position.y - 150 * spread + (90 + scatter(index + 3) * 180) * spread * progress + index % 5 * 6;
    if (y < -10 || y > viewport.height + 10) continue;
    context.save();
    context.translate(x, y);
    context.rotate(elapsed * .006 * (index % 2 ? 1 : -1) + index);
    context.scale(1, Math.abs(Math.cos(elapsed * .008 + index)) * .8 + .2);
    context.fillStyle = design.palette[index % design.palette.length];
    context.fillRect(-3, -1.5, 6, 3);
    context.restore();
  }
  context.restore();
}

function drawCelebration(context, target, elapsed, milestone, spread, viewport) {
  if (elapsed < 0) return;
  const design = celebrations[milestone] ?? { color: COLORS.gold, rings: 1, sparks: 4, radius: 28, village: 0 };
  const progress = cap(elapsed / (TIMING.finish - TIMING.arrival), 0, 1);
  const fade = cap((1 - progress) * 2.4, 0, 1);
  const reach = (12 + design.radius * (1 - (1 - progress) ** 2.7)) * spread;
  const inset = Math.max(design.village * 9 + 13, (design.radius + 18) * spread);
  const marginX = Math.min(inset, viewport.width * .35);
  const marginY = Math.min(inset, viewport.height * .35);
  const position = {
    x: cap(target.x, marginX, viewport.width - marginX),
    y: cap(target.y, marginY, viewport.height - marginY),
  };
  context.save();
  context.globalAlpha = fade;
  if (Math.hypot(position.x - target.x, position.y - target.y) > 4) {
    drawGlow(context, target.x, target.y, 17, design.color, .9);
    context.beginPath();
    context.moveTo(target.x, target.y);
    context.lineTo(position.x, position.y);
    context.strokeStyle = design.color;
    context.lineWidth = 1;
    context.setLineDash([2, 5]);
    context.stroke();
    context.setLineDash([]);
  }
  drawGlow(context, position.x, position.y, reach + 10, design.color, .48);
  if (design.aurora) drawAuroraArcs(context, position, reach * 1.23, design.color);
  for (let ring = 0; ring < design.rings; ring += 1) {
    context.strokeStyle = ring % 2 && design.contrast ? design.contrast : design.color;
    context.lineWidth = ring === 0 ? 1.8 : 1;
    circle(context, position, Math.max(4, reach - ring * 8));
    context.stroke();
  }
  for (let index = 0; index < design.sparks; index += 1) {
    const angle = index * fullCircle / design.sparks + .2;
    const radius = reach * (index % 2 ? .88 : 1.09);
    context.fillStyle = index % 3 === 1 && design.contrast ? design.contrast : design.color;
    drawSpark(context, position.x + Math.cos(angle) * radius, position.y + Math.sin(angle) * radius, 2.8 + (index % 3) * 1.2);
  }
  if (progress > .13) drawVillage(context, position, design.village, milestone === 'complete');
  if (milestone === 'complete') {
    context.fillStyle = COLORS.ivory;
    drawSpark(context, position.x, position.y - reach * .78, 11 * spread);
  }
  context.restore();
  const show = fireworks[milestone];
  if (show) {
    drawFireworks(context, position, elapsed, show, spread);
    if (show.confetti) drawConfetti(context, position, elapsed, show, spread, viewport);
  }
}

// Screen shake from gifts landing in the last moment; strongest for the biggest deliveries.
export function impactShake(flight, elapsed) {
  const { intensity } = flight.tier;
  if (intensity < .55 || elapsed < TIMING.drop || elapsed > TIMING.arrival) return 0;
  const recent = flight.drops.filter(drop => {
    const age = elapsed - TIMING.drop - (drop.landedAt ?? Infinity);
    return age >= 0 && age < 110;
  }).length;
  return Math.min(5, recent * (intensity - .5) * 1.6);
}

export function paintDeliveryFlight(context, { base, target, viewport, flight, elapsed, sprite, projectLanding, span }) {
  const path = span ? sweepPath(span, viewport) : undefined;
  const entry = path ? path.at(0) : { x: target.x + 30, y: target.y - 36 };
  const curve = trajectory(base, entry, viewport.height);
  drawShowerSky(context, flight, elapsed, viewport, target);
  if (elapsed < TIMING.drop) {
    const progress = elapsed / TIMING.drop;
    drawRibbon(context, curve, Math.max(0, progress - flight.tier.trail), progress, flight.tier);
    drawSleigh(context, sprite, curve(progress), curve(Math.max(0, progress - .025)), viewport.width, 1);
  } else if (path) {
    const time = elapsed - TIMING.drop;
    const opacity = cap(1 - (time - SWEEP * 1.05) / 420, 0, 1);
    if (opacity > 0) {
      context.save();
      context.globalAlpha = opacity;
      drawSweepTrail(context, path, time, flight.tier);
      context.restore();
      drawSleigh(context, sprite, path.at(time), path.at(Math.max(0, time - 40)), viewport.width, opacity);
    }
  }
  drawDrops(context, flight, elapsed, viewport, projectLanding, path);
  const spread = cap(viewport.width / 680, .62, 1.2);
  drawCelebration(context, target, elapsed - TIMING.arrival, flight.milestone, spread, viewport);
}
