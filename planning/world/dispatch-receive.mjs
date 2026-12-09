import { receivingPose, receptionPlan } from "./dispatch-receive-plan.mjs";

const atlas = new Image();
atlas.src = new URL("./art/gift-receivers.webp", import.meta.url).href;
atlas.decode().catch(() => {});
const cuts = [[0, 185, 333, 512], [0, 184, 338, 512], [0, 181, 333, 512],
  [0, 188, 335, 512], [0, 181, 332, 512], [0, 185, 333, 512]];
const hands = [
  [[119, 301], [255, 299], [401, 307]], [[104, 113], [263, 103], [413, 124]],
  [[121, 299], [265, 284], [412, 281]], [[116, 260], [263, 240], [409, 250]],
  [[109, 227], [258, 205], [408, 226]], [[117, 265], [250, 246], [408, 257]],
];
const awardColor = { first: "#ffd19a", ten: "#ffda78", half: "#a0f2de", complete: "#fff0b5" };
const clamp = (value, min, max) => Math.max(min, Math.min(max, value));
const mix = (from, to, t) => from + (to - from) * t;

function star(ctx, x, y, radius) {
  ctx.beginPath();
  for (let index = 0; index < 8; index++) {
    const angle = index * Math.PI / 4;
    const arm = radius * (index % 2 ? .22 : 1);
    const point = [x + Math.cos(angle) * arm, y + Math.sin(angle) * arm];
    if (index === 0) ctx.moveTo(...point);
    else ctx.lineTo(...point);
  }
  ctx.closePath();
  ctx.fill();
}

function gift(ctx, x, y, size, color, rotation) {
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(rotation);
  ctx.shadowColor = color;
  ctx.shadowBlur = size * .65;
  ctx.fillStyle = color;
  ctx.fillRect(-size * .49, -size * .34, size * .98, size * .79);
  ctx.fillRect(-size * .54, -size * .44, size * 1.08, size * .22);
  ctx.shadowBlur = 0;
  ctx.fillStyle = "#ffdfa0";
  ctx.fillRect(-size * .071, -size * .43, size * .142, size * .86);
  ctx.fillRect(-size * .48, size * .06, size * .96, size * .10);
  ctx.strokeStyle = "#ffe6a7";
  ctx.lineWidth = Math.max(1, size * .075);
  ctx.beginPath();
  ctx.moveTo(0, -size * .45);
  ctx.bezierCurveTo(-size * .58, -size * .53, -size * .32, -size * .89, 0, -size * .45);
  ctx.bezierCurveTo(size * .31, -size * .89, size * .57, -size * .53, 0, -size * .45);
  ctx.stroke();
  ctx.restore();
}

function glow(ctx, x, y, width, height, color) {
  ctx.save();
  ctx.translate(x, y);
  ctx.scale(1, height / width);
  const light = ctx.createRadialGradient(0, 0, 0, 0, 0, width);
  light.addColorStop(0, color);
  light.addColorStop(1, "transparent");
  ctx.fillStyle = light;
  ctx.fillRect(-width, -width, width * 2, width * 2);
  ctx.restore();
}

function drawChild(ctx, { slot, age, x, floor, size, color }) {
  const pose = receivingPose(age);
  const scale = size / 512;
  const from = cuts[pose][slot];
  const to = cuts[pose][slot + 1];
  const middle = (from + to) / 2;
  const jump = age >= 700 && age < 1430 ? Math.sin((age - 700) / 730 * Math.PI) * size * .11 : 0;
  const sway = Math.sin(age / 195 + slot) * Math.min(2, Math.max(0, age) / 100);
  const baseline = floor - (pose === 4 ? 0 : jump);
  const top = baseline - 490 * scale;
  ctx.save();
  glow(ctx, x, floor, size * .34, size * .10, "#ffe6a159");
  if (atlas.complete && atlas.naturalWidth) {
    ctx.drawImage(atlas, (pose % 3) * 512 + from, Math.floor(pose / 3) * 512, to - from, 512,
      x - (middle - from) * scale + sway, top, (to - from) * scale, size);
  }
  const fall = clamp((age - 100) / 340, 0, 1);
  const [handX, handY] = pose < 2 ? hands[2][slot] : hands[pose][slot];
  const px = x + (handX - middle) * scale + sway;
  const py = top + handY * scale - size * .01;
  if (age >= 100) {
    const depth = mix(-size * .67, 0, fall ** 1.9);
    gift(ctx, px + (1 - fall) * size * .11, py + depth, size * mix(.105, .145, fall), color, Math.PI * .95 * (1 - fall));
  }
  ctx.restore();
}

function drawBurst(ctx, x, y, elapsed, color, count, radius) {
  const t = clamp(elapsed / 940, 0, 1);
  if (elapsed < 0 || t === 1) return;
  ctx.save();
  ctx.globalAlpha = (1 - t) * .88;
  ctx.fillStyle = color;
  for (let index = 0; index < count; index++) {
    const angle = index * 2.39996;
    const distance = radius * (.18 + t * .85) * (.65 + (index % 5) * .15);
    star(ctx, x + Math.cos(angle) * distance, y + Math.sin(angle) * distance * .65, 2.4 + index % 4);
  }
  ctx.restore();
}

function paintReception(ctx, width, height, plan, anchors, elapsed) {
  const spriteSize = clamp(Math.min(width, height) * .066, 16, 35);
  const finaleColor = awardColor[plan.milestone] || "#f4cf9b";
  const performers = plan.children.map((child, index) => ({ ...child, point: anchors[index], index }));
  performers.sort((a, b) => (a.point?.y ?? 1) - (b.point?.y ?? 1));
  for (const { slot, delay, color, point, index } of performers) {
    if (!point) continue;
    const size = spriteSize * (1 + (index % 4 - 1.5) * .085);
    const age = elapsed - delay;
    const x = clamp(point.x * width, size * .24, width - size * .24);
    const floor = clamp(point.y * height, size * .78, height - 6);
    ctx.save();
    ctx.globalAlpha = clamp(elapsed / 130, 0, 1);
    drawChild(ctx, { slot, age, x, floor, color, size });
    drawBurst(ctx, x, floor - size * .49, age - 385, "#ffe2a3", Math.max(2, Math.ceil(plan.sparks / plan.children.length)), size * .68);
    if (plan.stars && index % Math.max(1, Math.floor(performers.length / 6)) === 0) {
      drawBurst(ctx, x, floor - size * .52, age - 690, finaleColor, Math.ceil(plan.stars / 2), size * 1.58);
      if (age > 690) {
        const aura = plan.milestone === "half" ? "#93eed764" : plan.milestone === "complete" ? "#ffe2a871" : "#ffda8528";
        glow(ctx, x, floor - size * .13, size *.64, size * .24, aura);
      }
    }
    ctx.restore();
  }
}

export function createReception(canvas) {
  const ctx = canvas.getContext("2d");
  let active;
  let frame;
  const render = time => {
    if (!active) return;
    const { width, height } = canvas.getBoundingClientRect();
    const density = Math.min(devicePixelRatio || 1, 2);
    const pixelWidth = Math.round(width * density);
    const pixelHeight = Math.round(height * density);
    if (canvas.width !== pixelWidth) canvas.width = pixelWidth;
    if (canvas.height !== pixelHeight) canvas.height = pixelHeight;
    ctx.setTransform(density, 0, 0, density, 0, 0);
    ctx.clearRect(0, 0, width, height);
    if (width > 0 && height > 0) paintReception(ctx, width, height, active.plan, active.anchors, time - active.start);
    frame = requestAnimationFrame(render);
  };

  function stop() {
    cancelAnimationFrame(frame);
    active = undefined;
    canvas.hidden = true;
  }

  return {
    play({ amount, milestone, anchors }) {
      stop();
      if (!anchors?.length) return;
      canvas.hidden = false;
      active = { plan: receptionPlan(amount, milestone), anchors, start: performance.now() };
      frame = requestAnimationFrame(render);
    },
    position(anchors) {
      if (active) active = { ...active, anchors };
    },
    stop,
  };
}
