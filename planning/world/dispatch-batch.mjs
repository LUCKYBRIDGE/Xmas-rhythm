import { earnedMilestone } from "./dispatch-rules.mjs";

export function reservedAmount(orders, exceptId) {
  return orders.reduce((total, { id, amount }) => id === exceptId ? total : total + amount, 0);
}

export function putOrder(orders, order, ready) {
  const { id, amount, target, sent } = order ?? {};
  const validCounts = [amount, target, sent, ready].every(Number.isSafeInteger);
  if (!validCounts || typeof id !== "string" || !id.trim() || amount < 1 || target < 1
    || sent < 0 || sent > target || ready < 0) {
    return { orders, error: "invalid-order" };
  }
  if (amount > target - sent) return { orders, error: "over-target" };
  if (amount > ready - reservedAmount(orders, id)) return { orders, error: "over-balance" };

  const entry = { id, amount, target, sent };
  const index = orders.findIndex(existing => existing.id === id);
  const updated = index < 0 ? [...orders, entry] : orders.with(index, entry);
  return { orders: updated, error: null };
}

function awardRank({ amount, target, sent }) {
  const earned = earnedMilestone(sent, sent + amount, target);
  return earned?.percent ?? (earned ? 1 : 0);
}

export function orderBatch(orders, priority = "progress") {
  return orders.map(order => ({ order, rank: awardRank(order) })).sort((first, second) => {
    const progress = second.rank - first.rank;
    const amount = second.order.amount - first.order.amount;
    return priority === "amount" ? amount || progress : progress || amount;
  }).map(({ order }) => order);
}
