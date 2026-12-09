export const MILESTONES = Object.freeze([
  { id: "ten", percent: 10, title: "첫 별이 켜졌어요", symbol: "✦" },
  { id: "half", percent: 50, title: "절반을 밝혔어요", symbol: "✧" },
  { id: "complete", percent: 100, title: "어린이 배달 완료!", symbol: "★" },
]);
const FIRST_DELIVERY = Object.freeze({ id: "first", title: "첫 선물 도착!", symbol: "✦" });
const TIERS = Object.freeze([
  { id: "large", minimum: 500000, title: "오로라 선물 폭포", streams: 3, cadence: 0, particles: 48 },
  { id: "large", minimum: 100000, title: "황금 선물 폭포", streams: 2, cadence: 0, particles: 48 },
  { id: "medium", minimum: 10000, title: "별빛 선물 줄기", streams: 1, cadence: 95, particles: 24 },
  { id: "small", minimum: 100, title: "선물 소나기", streams: 0, cadence: 220, particles: 12 },
  { id: "small", minimum: 1, title: "종소리 배달", streams: 0, cadence: 360, particles: 12 },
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

// Prefer a country that can take the entire load and is then closest to completion.
// If none fits, offer the largest remaining capacity first.
export function nextDestinations(places, sent, from, load) {
  if (!(load > 0)) return [];
  return places.filter(place => place.id !== from)
    .map(place => ({ place, room: Math.max(0, place.target - (sent[place.id] || 0)) }))
    .filter(({ room }) => room > 0)
    .sort((a, b) => (a.room >= load && b.room >= load ? a.room - b.room : b.room - a.room)
      || a.place.id.localeCompare(b.place.id))
    .slice(0, 3);
}
