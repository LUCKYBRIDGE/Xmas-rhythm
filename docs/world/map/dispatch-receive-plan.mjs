import { deliveryStyle } from "./dispatch-rules.mjs";

export const RECEIVER_CUTS = [[0, 185, 333, 512], [0, 184, 338, 512], [0, 181, 333, 512],
  [0, 188, 335, 512], [0, 181, 332, 512], [0, 185, 333, 512]];
export const RECEIVER_HANDS = [
  [[119, 301], [255, 299], [401, 307]], [[104, 113], [263, 103], [413, 124]],
  [[121, 299], [265, 284], [412, 281]], [[116, 260], [263, 240], [409, 250]],
  [[109, 227], [258, 205], [408, 226]], [[117, 265], [250, 246], [408, 257]],
];

const colors = ["#e84c69", "#49b399", "#ecab59", "#6b9be4", "#e47ea5"];
const accoladeStars = { first: 4, ten: 8, half: 12, complete: 16 };
const sparksByTier = { small: 6, medium: 12, large: 22 };

export function receptionPlan(amount, milestone = null) {
  const { id: tier } = deliveryStyle(amount);
  // A few large receivers read better on the map than a crowd of tiny figures.
  const count = tier === "small" ? Math.min(amount, 4) : tier === "medium" ? 6 : amount >= 500000 ? 9 : 8;
  return {
    children: Array.from({ length: count }, (_, index) => ({
      slot: (index + 1) % 3,
      delay: Math.round(index * 560 / Math.max(count - 1, 1)) + (index % 3) * 17,
      color: colors[(index * 7 + 1) % colors.length],
    })),
    tier,
    milestone,
    sparks: sparksByTier[tier],
    stars: accoladeStars[milestone] ?? 0,
  };
}

export function receivingPose(elapsed) {
  if (elapsed < 150) return 0;
  if (elapsed < 375) return 1;
  if (elapsed < 525) return 2;
  if (elapsed < 860) return 3;
  if (elapsed < 1190) return 4;
  return 5;
}

// Centre of the parcel when the receiver closes their hands (atlas pose 2).
export const CATCH_TIME = 440;
export function catchPoint(anchor, viewport, index, slot) {
  const { width, height } = viewport;
  const size = Math.min(66, Math.max(30, Math.min(width, height) * .12)) * (1 + (index % 4 - 1.5) * .085);
  const x = Math.min(width - size * .24, Math.max(size * .24, anchor.x * width));
  const floor = Math.min(height - 6, Math.max(size * .78, anchor.y * height));
  const offsetX = [121 - 90.5, 265 - 257, 412 - 422.5][slot];
  const handY = [299, 284, 281][slot];
  return { x: x + offsetX * size / 512 + 2 * Math.sin(CATCH_TIME / 195 + slot),
    y: floor + (handY - 490) * size / 512 - size * .01 };
}
