const color = {
  coast: '#a0cad5b8',
  ordinary: '#a8bdcb9e',
  special: '#ddccdedd',
  neutral: '#454b62',
  hatch: '#8c8da278',
  // Disputed areas stay red until every claimant reaches silver, then gold.
  disputed: { red: '#a8323f', silver: '#c7d2e6', gold: '#f0c96a' },
  disputedHatch: { red: '#ffb3a878', silver: '#5d6b8a80', gold: '#9a6b1f80' },
};

export function disputeMedal(claimants, medalOf) {
  const medals = claimants.map(medalOf).filter(medal => medal !== undefined);
  if (medals.length < 2) return 'red';
  if (medals.every(medal => medal === 'gold')) return 'gold';
  return medals.every(medal => medal === 'silver' || medal === 'gold') ? 'silver' : 'red';
}

export function projectedPaths(rows, project, closed) {
  return rows.map(rings => {
    const path = new Path2D();
    const bounds = { minX: Infinity, maxX: -Infinity, minY: Infinity, maxY: -Infinity };
    for (const ring of rings) {
      for (let i = 0; i < ring.length; i += 2) {
        const { x, y } = project(ring[i], ring[i + 1]);
        if (i === 0) path.moveTo(x, y);
        else path.lineTo(x, y);
        bounds.minX = Math.min(bounds.minX, x);
        bounds.maxX = Math.max(bounds.maxX, x);
        bounds.minY = Math.min(bounds.minY, y);
        bounds.maxY = Math.max(bounds.maxY, y);
      }
      if (closed) path.closePath();
    }
    return { path, bounds };
  });
}

function intersects(bounds, box) {
  return bounds.maxX >= box.left && bounds.minX <= box.right
    && bounds.maxY >= box.top && bounds.minY <= box.bottom;
}

function visibleBox({ x, y, scale }, { width, height }) {
  return { left: -x / scale, top: -y / scale, right: (width - x) / scale, bottom: (height - y) / scale };
}

function transform(ctx, view) {
  ctx.translate(view.x, view.y);
  ctx.scale(view.scale, view.scale);
  ctx.lineJoin = 'round';
  ctx.lineCap = 'round';
}

export function paintCoast(ctx, polygons, view, viewport, landFill) {
  const box = visibleBox(view, viewport);
  ctx.save();
  transform(ctx, view);
  ctx.fillStyle = landFill;
  ctx.strokeStyle = color.coast;
  ctx.lineWidth = (view.scale > viewport.width ? 1 : .86) / view.scale;
  for (const { path, bounds } of polygons) {
    if (!intersects(bounds, box)) continue;
    ctx.fill(path, 'evenodd');
    ctx.stroke(path);
  }
  ctx.restore();
}

function paintNeutralArea(ctx, path, bounds, view, viewport, fill = color.neutral, hatch = color.hatch) {
  ctx.fillStyle = fill;
  ctx.fill(path, 'evenodd');
  if (view.scale <= viewport.width * .4) return;
  ctx.save();
  ctx.clip(path, 'evenodd');
  const box = visibleBox(view, viewport);
  const left = Math.max(bounds.minX, box.left);
  const right = Math.min(bounds.maxX, box.right);
  const top = Math.max(bounds.minY, box.top);
  const bottom = Math.min(bounds.maxY, box.bottom);
  const span = bottom - top;
  const gap = 7 / view.scale;
  ctx.beginPath();
  for (let x = left - span; x <= right + gap; x += gap) {
    ctx.moveTo(x, bottom);
    ctx.lineTo(x + span, top);
  }
  ctx.strokeStyle = hatch;
  ctx.lineWidth = .8 / view.scale;
  ctx.stroke();
  ctx.restore();
}

export function paintBoundaries(ctx, layers, view, viewport, { ordinary = true, medalOf = () => undefined } = {}) {
  const box = visibleBox(view, viewport);
  ctx.save();
  transform(ctx, view);
  for (const { path, bounds } of layers.neutral) {
    if (intersects(bounds, box)) paintNeutralArea(ctx, path, bounds, view, viewport);
  }
  for (const { path, bounds, claimants } of layers.disputed ?? []) {
    if (!intersects(bounds, box)) continue;
    const medal = disputeMedal(claimants, medalOf);
    paintNeutralArea(ctx, path, bounds, view, viewport, color.disputed[medal], color.disputedHatch[medal]);
  }
  if (ordinary) {
    ctx.strokeStyle = color.ordinary;
    ctx.lineWidth = (view.scale > viewport.width ? .95 : .72) / view.scale;
    for (const { path, bounds } of layers.ordinary) {
      if (intersects(bounds, box)) ctx.stroke(path);
    }
  }
  ctx.strokeStyle = color.special;
  ctx.lineWidth = (view.scale > viewport.width ? 1.3 : .95) / view.scale;
  ctx.setLineDash([3.6 / view.scale, 3.2 / view.scale]);
  for (const { path, bounds } of layers.special) {
    if (intersects(bounds, box)) ctx.stroke(path);
  }
  ctx.restore();
}

function star(ctx, x, y, size) {
  ctx.beginPath();
  for (let index = 0; index < 8; index += 1) {
    const angle = index * Math.PI / 4;
    const length = index % 2 ? size * .3 : size;
    ctx.lineTo(x + Math.cos(angle) * length, y + Math.sin(angle) * length);
  }
  ctx.closePath();
  ctx.fill();
}

// Twinkling highlight for disputed areas and the regions that claim them.
// shapes: [{ path, bounds, sparkles: [{ x, y, phase }] }] in projected world units.
export function paintTwinkle(ctx, shapes, view, viewport, time, { strength = 1, animate = true, tint = '#fff1b8' } = {}) {
  if (strength <= 0) return;
  const box = visibleBox(view, viewport);
  const pulse = animate ? .5 + .5 * Math.sin(time * .0085) : .75;
  ctx.save();
  transform(ctx, view);
  for (const shape of shapes) {
    if (!intersects(shape.bounds, box)) continue;
    ctx.save();
    ctx.globalAlpha = strength * (.12 + .2 * pulse);
    ctx.fillStyle = tint;
    ctx.fill(shape.path, 'evenodd');
    ctx.globalAlpha = strength * (.5 + .5 * pulse);
    ctx.shadowColor = tint;
    ctx.shadowBlur = 12;
    ctx.strokeStyle = tint;
    ctx.lineWidth = 2 / view.scale;
    ctx.stroke(shape.path);
    ctx.restore();
    ctx.fillStyle = '#fffbe8';
    for (const { x, y, phase } of shape.sparkles ?? []) {
      const glint = animate ? Math.max(0, Math.sin(time * .0062 + phase)) ** 2 : .55;
      if (glint < .05) continue;
      ctx.globalAlpha = strength * glint;
      star(ctx, x, y, (2.2 + 4.2 * glint) / view.scale);
    }
    ctx.globalAlpha = 1;
  }
  ctx.restore();
}

export function pointInNeutralArea(context, regions, { x, y }) {
  return regions.some(({ path, bounds }) => x >= bounds.minX && x <= bounds.maxX
    && y >= bounds.minY && y <= bounds.maxY && context.isPointInPath(path, x, y, 'evenodd'));
}
