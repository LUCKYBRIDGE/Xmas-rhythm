// A local atlas plate, painted once on entry and again when the stage is resized.
import { regions, REGION_FIELDS } from './data/regions.mjs';
import { countries } from './data/world-countries.mjs';
import { detailedCountries } from './data/receiver-country-boundaries.mjs';
import { disputedAreas, neutralRings, ordinaryLines, specialLines } from './data/boundary-lines.mjs';
import { paintBoundaries, pointInNeutralArea, projectedPaths } from './dispatch-boundaries.mjs';
import { focusBounds, sampleLandings } from './dispatch-map.mjs';

const RAD = Math.PI / 180;
const TURN = Math.PI * 2;
const places = new Map(regions.map(row => [row[0], Object.fromEntries(REGION_FIELDS.map((field, i) => [field, row[i]]))]));
const details = new Map(detailedCountries);
// Use the same detailed receiver coastlines as the manual country closeup.
const outlines = new Map([...countries, ...detailedCountries.filter(([code]) => ['KOR', 'TGO', 'VAT', 'TUV-FUNAFUTI'].includes(code))]);
const point = (lon, lat) => ({ x: lon * RAD, y: -lat * RAD });
const wrapNear = (lon, anchor) => lon + 360 * Math.round((anchor - lon) / 360);
const defaultAim = { x: .5, y: .55 };

function localRings(place) {
  if (place.iso3 === 'TUV') return details.get('TUV-FUNAFUTI');
  if (place.iso3 === 'VAT') return details.get('VAT');
  // Keep the Korean-view geometry, including the special Korean islands.
  return outlines.get(place.code);
}

export function arrivalCamera(areaId, width, height) {
  const place = places.get(areaId);
  if (!place || width <= 0 || height <= 0) return null;
  const rings = localRings(place);
  // The mainland US closeup excludes Alaska and Hawaii. The wider fit retains nearby island groups elsewhere.
  const nearbyRatio = place.iso3 === 'USA' ? .08 : 1.25;
  const bounds = rings && focusBounds(rings, (lon, lat) => point(wrapNear(lon, place.lon), lat), nearbyRatio);
  const center = bounds ? { lon: (bounds.minX + bounds.maxX) / (2 * RAD),
    lat: -(bounds.minY + bounds.maxY) / (2 * RAD) } : { lon: place.lon, lat: place.lat };
  const aspect = Math.cos(center.lat * RAD);
  const spanX = bounds ? bounds.maxX - bounds.minX : 4 * RAD;
  const spanY = bounds ? bounds.maxY - bounds.minY : 3 * RAD;
  const minimumSpan = .001 * RAD;
  const scale = Math.min(width * .69 / Math.max(minimumSpan, spanX * aspect),
    height * .72 / Math.max(minimumSpan, spanY));
  const origin = point(center.lon, center.lat);
  return { center, aspect, scale, aim: defaultAim, pin: !rings, bounds,
    x: width * defaultAim.x / aspect - origin.x * scale, y: height * defaultAim.y - origin.y * scale };
}

let atlas;
function atlasPaths() {
  if (atlas) return atlas;
  const cover = rows => projectedPaths(rows, point, true);
  const lines = rows => projectedPaths(rows.map(ring => [ring]), point, false);
  const entries = [...outlines];
  const shapes = cover(entries.map(([, rings]) => rings));
  atlas = {
    land: new Map(entries.map(([code], index) => [code, shapes[index]])),
    ordinary: lines(ordinaryLines), special: lines(specialLines), neutral: cover(neutralRings),
    disputed: cover(disputedAreas.map(([, rings]) => rings)).map((shape, i) => ({ ...shape, claimants: disputedAreas[i][0] })),
  };
  return atlas;
}

function within(bounds, view, { width, height }) {
  return bounds.maxX * view.scale + view.x >= 0 && bounds.minX * view.scale + view.x <= width
    && bounds.maxY * view.scale + view.y >= 0 && bounds.minY * view.scale + view.y <= height;
}

function graticule(ctx, view, width, height) {
  const desired = 68 / view.scale / RAD;
  const unit = 10 ** Math.floor(Math.log10(desired));
  const degrees = [1, 2, 5, 10].find(multiplier => multiplier * unit >= desired) * unit;
  const gap = degrees * RAD * view.scale;
  ctx.beginPath();
  for (let x = view.x % gap; x < width; x += gap) { ctx.moveTo(x, 0); ctx.lineTo(x, height); }
  for (let y = view.y % gap; y < height; y += gap) { ctx.moveTo(0, y); ctx.lineTo(width, y); }
  ctx.lineWidth = .7;
  ctx.strokeStyle = '#a9e1cf29';
  ctx.stroke();
}

const medalColors = {
  unfilled: ["#6fa69e", "#518380", "#3d686b"],
  bronze: ['#f4c394', '#c7885d', '#935739'],
  silver: ['#e4f1f5', '#a1b6c6', '#6e8799'],
  gold: ['#ffe6a8', '#dbba70', '#b07c47'],
};

function landLayer(ctx, view, viewport, selected, layers, medal) {
  ctx.save();
  ctx.translate(view.x, view.y);
  ctx.scale(view.scale, view.scale);
  ctx.fillStyle = '#275256';
  for (const shape of layers.land.values()) {
    if (within(shape.bounds, view, viewport)) ctx.fill(shape.path, 'evenodd');
  }
  if (selected && within(selected.bounds, view, viewport)) {
    const glow = ctx.createLinearGradient(0, -view.y / view.scale, 0, (viewport.height - view.y) / view.scale);
    const [light, middle, dark] = medalColors[medal ?? "unfilled"];
    glow.addColorStop(0, light);
    glow.addColorStop(.49, middle);
    glow.addColorStop(1, dark);
    ctx.fillStyle = glow;
    ctx.shadowColor = '#eac879aa';
    ctx.shadowBlur = 11;
    ctx.fill(selected.path, 'evenodd');
  }
  ctx.restore();
  paintBoundaries(ctx, layers, view, viewport);
}

function landAim(ctx, selected, layers, view, width, height) {
  if (!selected) return { ...defaultAim, landings: [defaultAim] };
  const excluded = [...layers.neutral, ...layers.disputed];
  const bounds = view.bounds;
  const center = { x: (bounds.minX + bounds.maxX) / 2, y: (bounds.minY + bounds.maxY) / 2 };
  const samples = sampleLandings(center, bounds, 30, ({ x, y }) => {
    const world = { x: wrapNear(x / RAD, 0) * RAD, y };
    return ctx.isPointInPath(selected.path, world.x, y, 'evenodd') && !pointInNeutralArea(ctx, excluded, world);
  });
  const points = samples.map(({ x, y }) => ({ x: (view.x + x * view.scale) * view.aspect / width,
    y: (view.y + y * view.scale) / height }));
  const aim = points[0] ?? defaultAim;
  return { ...aim, landings: points.length ? points : [aim] };
}

function drawBeacon(ctx, x, y, pin) {
  const reach = pin ? 24 : 14;
  const halo = ctx.createRadialGradient(x, y, 0, x, y, reach);
  halo.addColorStop(0, '#fff1aaab');
  halo.addColorStop(1, '#ffda8700');
  ctx.fillStyle = halo;
  ctx.fillRect(x - reach, y - reach, reach * 2, reach * 2);
  ctx.strokeStyle = '#fff0b2cc';
  ctx.lineWidth = 1;
  ctx.beginPath();
  ctx.arc(x, y, pin ? 10 : 6, 0, TURN);
  ctx.stroke();
  ctx.fillStyle = '#fff4d0';
  ctx.beginPath();
  ctx.arc(x, y, pin ? 3.5 : 2, 0, TURN);
  ctx.fill();
}

export function drawArrivalMap(canvas, areaId, medal, density = globalThis.devicePixelRatio || 1) {
  const { width, height } = canvas.getBoundingClientRect();
  const view = arrivalCamera(areaId, width, height);
  const ctx = canvas.getContext('2d');
  if (!view || !ctx) return defaultAim;
  const dpr = Math.min(2, density);
  canvas.width = Math.round(width * dpr);
  canvas.height = Math.round(height * dpr);
  const place = places.get(areaId);
  const layers = atlasPaths();
  const code = place.iso3 === 'TUV' ? 'TUV-FUNAFUTI' : place.code ?? place.iso3;
  const selected = layers.land.get(code);
  const aim = landAim(ctx, selected, layers, view, width, height);

  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  const water = ctx.createRadialGradient(width * .46, height * .47, 0, width * .5, height * .5, Math.max(width, height) * .8);
  water.addColorStop(0, '#1b5158');
  water.addColorStop(.55, '#11343f');
  water.addColorStop(1, '#081d2c');
  ctx.fillStyle = water;
  ctx.fillRect(0, 0, width, height);
  const viewport = { width: width / view.aspect, height };
  ctx.save();
  ctx.scale(view.aspect, 1);
  for (const copy of [-1, 0, 1]) {
    const frame = { ...view, x: view.x + copy * TURN * view.scale };
    if (within({ minX: -Math.PI, maxX: Math.PI, minY: -Math.PI / 2, maxY: Math.PI / 2 }, frame, viewport)) {
      landLayer(ctx, frame, viewport, selected, layers, medal);
    }
  }
  graticule(ctx, view, viewport.width, height);
  ctx.restore();

  const vignette = ctx.createRadialGradient(width * .5, height * .55, Math.min(width, height) * .21,
    width * .5, height * .55, Math.max(width, height) * .7);
  vignette.addColorStop(0, '#06182000');
  vignette.addColorStop(1, '#061820b8');
  ctx.fillStyle = vignette;
  ctx.fillRect(0, 0, width, height);
  drawBeacon(ctx, width * aim.x, height * aim.y, view.pin);
  return aim;
}
