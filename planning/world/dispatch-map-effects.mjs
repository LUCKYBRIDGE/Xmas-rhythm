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

export function deliveryShower(amount) {
  const style = deliveryStyle(amount);
  const tier = { ...showers[style.id], id: style.id, count: style.particles };
  const drops = Array.from({ length: tier.count }, (_, index) => {
    const depth = index % 5 === 3 ? 2 : index % 2;
    const seed = scatter(index + 7);
    return {
      depth, seed,
      delay: tier.count <= 2 ? index * 210 : (index % 3) * 217 + seed * 180,
      angle: index * 2.39996323,
      duration: 630 + depth * 71 + scatter(index + 91) * 120,
      variant: index % giftPalettes.length,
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

function drawDropImpact(context, x, y, elapsed, color) {
  const progress = cap(elapsed / 350, 0, 1);
  if (progress >= 1) return;
  const radius = 2 + progress * 16;
  context.save();
  context.globalAlpha = (1 - progress) * .9;
  context.strokeStyle = color;
  context.lineWidth = 1;
  circle(context, { x, y }, radius);
  context.stroke();
  context.fillStyle = COLORS.ivory;
  drawSpark(context, x + radius * .38, y - radius * .6, 2.4 * (1 - progress));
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

function drawLocalDrop(context, drop, age, landing, viewport, flight) {
  const { angle, duration, depth, seed, variant } = drop;
  if (age >= duration) {
    drawDropImpact(context, landing.x, landing.y, age - duration, flight.tier.edge);
    return;
  }
  const layer = FALL_LAYERS[depth];
  const progress = age / duration;
  const fall = .12 * progress + .88 * progress ** 1.7;
  const drift = Math.cos(angle) * Math.min(viewport.width * .11, 65) * layer.size;
  const x = landing.x + drift * (1 - progress) + Math.sin(progress * Math.PI) * 8 * Math.sin(angle);
  const y = landing.y - layer.height * viewport.height * (1 - fall);
  const size = cap(Math.min(viewport.width, viewport.height) * .020, 4, 11) * layer.size
    * (.72 + seed * .28 + .20 * (1 - progress));
  context.save();
  context.globalAlpha *= layer.alpha * cap(progress * 9, 0, 1);
  drawGiftTail(context, x, y, x - drift * .12, y - (12 + 67 * progress) * layer.size,
    giftPalettes[variant][0], .79, .6 + layer.size * 1.25);
  drawGift(context, x, y, size, Math.cos(angle) * (.28 + progress * .70), variant);
  context.restore();
}

function drawDrops(context, flight, elapsed, viewport, projectLanding) {
  for (let depth = 0; depth < FALL_LAYERS.length; depth += 1) {
    for (const drop of flight.drops) {
      const age = elapsed - TIMING.drop - drop.delay;
      if (drop.depth !== depth || age < 0) continue;
      drawLocalDrop(context, drop, age, projectLanding(drop.landing), viewport, flight);
    }
  }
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

function drawGoldenStreaks(context, elapsed, viewport, target, count, color) {
  const { width, height } = viewport;
  const span = width * .66;
  const center = cap(target.x, span / 2, width - span / 2);
  context.strokeStyle = color;
  context.lineWidth = 1.15;
  context.lineCap = 'round';
  context.beginPath();
  for (let index = 0; index < count; index += 1) {
    const pace = .61 + scatter(index + count) * 1.03;
    const fall = (scatter(index + 54) + elapsed * .00078 * pace) % 1;
    const x = center + span * (((index * .618 + .05) % 1) - .5);
    const y = fall * height;
    const tail = 8 + scatter(index + 22) * 34;
    context.moveTo(x - 2 - tail * .15, y - tail);
    context.lineTo(x, y);
  }
  context.stroke();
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
  context.globalAlpha *= large ? .52 : .30;
  drawGoldenStreaks(context, elapsed, viewport, target, large ? 32 : 14, '#ffd489');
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
}

export function paintDeliveryFlight(context, { base, target, viewport, flight, elapsed, sprite, projectLanding }) {
  const curve = trajectory(base, { x: target.x + 30, y: target.y - 36 }, viewport.height);
  const progress = cap(elapsed / TIMING.drop, 0, 1) * .97;
  const opacity = cap(1 - (elapsed - TIMING.drop) / 730, 0, 1);
  drawShowerSky(context, flight, elapsed, viewport, target);
  if (opacity > 0) {
    context.save();
    context.globalAlpha = opacity;
    drawRibbon(context, curve, Math.max(0, progress - flight.tier.trail), progress, flight.tier);
    context.restore();
    drawSleigh(context, sprite, curve(progress), curve(Math.max(0, progress - .025)), viewport.width, opacity);
  }
  drawDrops(context, flight, elapsed, viewport, projectLanding);
  const spread = cap(viewport.width / 680, .62, 1.2);
  drawCelebration(context, target, elapsed - TIMING.arrival, flight.milestone, spread, viewport);
}
