export const MILESTONES = Object.freeze([
  { id: "ten", percent: 10, title: "첫 별이 켜졌어요", symbol: "✦" },
  { id: "half", percent: 50, title: "절반을 밝혔어요", symbol: "✧" },
  { id: "complete", percent: 100, title: "어린이 배달 완료!", symbol: "★" },
]);
const FIRST_DELIVERY = Object.freeze({ id: "first", title: "첫 선물 도착!", symbol: "✦" });
const TIERS = Object.freeze([
  { id: "large", minimum: 100000, title: "황금 선물비", particles: 48 },
  { id: "medium", minimum: 10000, title: "별빛 배달", particles: 24 },
  { id: "small", minimum: 1, title: "종소리 배달", particles: 12 },
]);

export function deliveryStyle(amount) {
  const tier = TIERS.find(({ minimum }) => amount >= minimum);
  return tier && { ...tier, particles: Math.min(amount, tier.particles) };
}

export function earnedMilestone(previous, sent, target) {
  const earned = MILESTONES.findLast(({ percent }) =>
    previous * 100 < target * percent && sent * 100 >= target * percent);
  return earned ?? (previous === 0 && sent > 0 ? FIRST_DELIVERY : null);
}

export function nextMilestone(sent, target) {
  const next = MILESTONES.find(({ percent }) => sent * 100 < target * percent);
  return next ? { ...next, amount: Math.ceil(target * next.percent / 100) - sent } : null;
}

export function formatPercent(sent, target) {
  if (sent === 0) return "0%";
  if (sent === target) return "100%";
  const basisPoints = Math.floor(sent * 10000 / target);
  return basisPoints ? (basisPoints / 100).toFixed(2) + "%" : "0.01% 미만";
}

export function territoryMedal(sent, target) {
  if (sent <= 0) return null;
  if (sent >= target) return "gold";
  return sent >= Math.ceil(target / 2) ? "silver" : "bronze";
}

export function quoteDelivery(raw, { ready, sent, target }) {
  const value = raw.normalize("NFKC").trim();
  const amount = /^(?:[0-9]+|[0-9]{1,3}(?:,[0-9]{3})+)$/.test(value)
    ? Number(value.replaceAll(",", "")) : NaN;
  const remaining = target - sent;
  const limit = Math.min(ready, remaining);
  const valid = Number.isSafeInteger(amount) && amount >= 1 && amount <= limit;
  return { sent, raw, amount, remaining, limit, valid, projected: valid ? sent + amount : sent };
}
