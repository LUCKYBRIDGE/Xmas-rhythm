import { deliveryStyle } from "./dispatch-rules.mjs";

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
