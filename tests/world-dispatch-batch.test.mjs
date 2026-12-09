import test from "node:test";
import assert from "node:assert/strict";
import { orderBatch, putOrder, reservedAmount } from "../planning/world/dispatch-batch.mjs";

const giftOrder = (id, amount, target = 100, sent = 0) => ({ id, amount, target, sent });

test("adds different countries and excludes the edited reservation", () => {
  const korea = giftOrder("410", 32);
  const tuvalu = giftOrder("798", 28);
  const startingOrders = Object.freeze([Object.freeze(korea)]);
  const result = putOrder(startingOrders, tuvalu, 75);
  assert.deepEqual(result, { orders: [korea, tuvalu], error: null });
  assert.deepEqual(startingOrders, [korea]);
  assert.equal(reservedAmount(result.orders), 60);
  assert.equal(reservedAmount(result.orders, "410"), 28);
  assert.equal(reservedAmount([], "410"), 0);
});

test("replaces a destination in its original slot without charging its old reservation", () => {
  const korea = Object.freeze(giftOrder("410", 40));
  const tuvalu = Object.freeze(giftOrder("798", 20));
  const startingOrders = Object.freeze([korea, tuvalu]);
  const changed = giftOrder("410", 55, 100, 45);
  const result = putOrder(startingOrders, changed, 75);
  assert.deepEqual(result, { orders: [changed, tuvalu], error: null });
  assert.equal(reservedAmount(result.orders), 75);
  assert.deepEqual(startingOrders, [korea, tuvalu]);
});

test("rejects cumulative oversubscription and the country's remaining target", () => {
  const orders = Object.freeze([giftOrder("410", 40), giftOrder("798", 20)]);
  const overBalance = putOrder(orders, giftOrder("410", 56), 75);
  assert.deepEqual(overBalance, { orders, error: "over-balance" });
  assert.strictEqual(overBalance.orders, orders);
  const overTarget = putOrder(orders, giftOrder("798", 5, 100, 96), 75);
  assert.deepEqual(overTarget, { orders, error: "over-target" });
  assert.strictEqual(overTarget.orders, orders);
});

test("rejects invalid order quantities, destination IDs, counts, and balances", () => {
  const orders = Object.freeze([]);
  const cases = [
    [null, 100], [giftOrder("", 1), 100], [giftOrder(" ", 1), 100], [giftOrder(410, 1), 100],
    [giftOrder("410", 0), 100], [giftOrder("410", -1), 100], [giftOrder("410", 1.5), 100],
    [giftOrder("410", Number.MAX_SAFE_INTEGER + 1), 100],
    [giftOrder("410", 1, 0), 100], [giftOrder("410", 1, 1, 2), 100], [giftOrder("410", 1, 100, -1), 100],
    [giftOrder("410", 1), NaN], [giftOrder("410", 1), -1],
  ];
  for (const [order, ready] of cases) assert.deepEqual(putOrder(orders, order, ready), { orders, error: "invalid-order" });
});

test("progress priority uses a newly crossed milestone rather than raw country percentage", () => {
  const orders = Object.freeze([
    giftOrder("large", 100000, 6446600),
    giftOrder("existing", 800, 100000, 60000),
    giftOrder("half", 20, 100, 40),
    giftOrder("ten", 1, 100, 9),
    giftOrder("complete", 1, 100, 99),
  ]);
  assert.deepEqual(orderBatch(orders, "progress").map(({ id }) => id), ["complete", "half", "ten", "large", "existing"]);
  assert.deepEqual(orderBatch(orders, "amount").map(({ id }) => id), ["large", "existing", "half", "complete", "ten"]);
  assert.deepEqual(orders.map(({ id }) => id), ["large", "existing", "half", "ten", "complete"]);
});

test("uses larger shipments as the progress tie breaker, then preserves input order on exact ties", () => {
  const orders = Object.freeze([
    giftOrder("a", 10, 1000),
    giftOrder("b", 15, 1000),
    giftOrder("c", 10, 1000),
  ]);
  for (const priority of ["progress", "amount"]) {
    assert.deepEqual(orderBatch(orders, priority).map(({ id }) => id), ["b", "a", "c"]);
    assert.deepEqual(orderBatch([], priority), []);
  }
});
