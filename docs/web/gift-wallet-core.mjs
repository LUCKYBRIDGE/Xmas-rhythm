// Shared gift wallet rules (contract v1). Pure functions: no storage, no DOM.
// Every amount is a count of single gifts. Play results arrive as bundles (1 bundle = 10,000 gifts).

export const BUNDLE = 10_000;
export const START_GIFTS = 5_000_000;
export const SCHEMA_VERSION = 1;
export const DATASET_ID = "wpp2024-2026-tgo202601-v1";
export const AREA_COUNT = 237;
export const COHORTS = ["child", "youth", "mature", "middle", "senior"];
// Formal songs: entry needs the chart's maximum bundles in stock. Practice and sections are free.
export const SONG_LIMITS = Object.freeze({ carol: 69, jingle: 125 });
export const PROFILE_KEY = "main";

export const CODES = Object.freeze({
  INSUFFICIENT_STOCK: "INSUFFICIENT_STOCK",
  OVER_TARGET: "OVER_TARGET",
  LOCKED_COHORT: "LOCKED_COHORT",
  INVALID_AMOUNT: "INVALID_AMOUNT",
  UNKNOWN_RUN: "UNKNOWN_RUN",
  RUN_CANCELED: "RUN_CANCELED",
  RUN_CONFLICT: "RUN_CONFLICT",
  OPERATION_CONFLICT: "OPERATION_CONFLICT",
  UNKNOWN_COMMAND: "UNKNOWN_COMMAND",
  SAVE_UNAVAILABLE: "SAVE_UNAVAILABLE",
});

const isCount = value => Number.isSafeInteger(value) && value >= 0;
const balances = profile => ({ owned: profile.owned, ready: profile.ready, dispatched: profile.dispatched });
const fail = code => ({ ok: false, code });

export function newProfile(profileId, now = Date.now()) {
  return {
    key: PROFILE_KEY, profileId, epoch: 1, schemaVersion: SCHEMA_VERSION, datasetId: DATASET_ID,
    revision: 1, owned: START_GIFTS, ready: 0, dispatched: 0, earnedBundles: 0,
    completed: { child: 0 }, unlocked: ["child"], createdAt: now,
  };
}

export function conserved(profile) {
  return [profile.owned, profile.ready, profile.dispatched, profile.earnedBundles].every(isCount)
    && profile.owned + profile.ready + profile.dispatched === START_GIFTS + profile.earnedBundles * BUNDLE;
}

export function deliveryKey(areaId, cohortId) {
  return areaId + "/" + cohortId;
}

// Which records a command needs. The storage adapter reads them inside one transaction.
export function readsFor(command) {
  switch (command?.type) {
    case "startRun": case "finishRun": case "cancelRun":
      return { run: command.runId, operation: "finish/" + command.runId };
    case "dispatch":
      return { operation: command.operationId, delivery: deliveryKey(command.areaId, command.cohortId ?? "child") };
    default:
      return {};
  }
}

// Decide a command against the records read in the same transaction.
// Returns { ok, writes: { profile?, run?, operation?, delivery? }, receipt } or { ok: false, code }.
export function plan(command, view, now = Date.now()) {
  const profile = view.profile;
  if (!profile || !conserved(profile)) return fail(CODES.SAVE_UNAVAILABLE);
  switch (command?.type) {
    case "startRun": return planStart(command, view, now);
    case "finishRun": return planFinish(command, view, now);
    case "cancelRun": return planCancel(command, view, now);
    case "dispatch": return planDispatch(command, view, now);
    default: return fail(CODES.UNKNOWN_COMMAND);
  }
}

function bump(profile, change) {
  return { ...profile, ...change, revision: profile.revision + 1 };
}

function planStart({ runId, kind, songId = "" }, { profile, run }, now) {
  if (typeof runId !== "string" || !runId || !["punch", "delivery"].includes(kind)) return fail(CODES.INVALID_AMOUNT);
  const maxBundles = kind === "delivery" ? SONG_LIMITS[songId] : 0;
  if (kind === "delivery" && !maxBundles) return fail(CODES.INVALID_AMOUNT);
  if (run) {
    if (run.kind !== kind || run.songId !== songId) return fail(CODES.RUN_CONFLICT);
    return { ok: true, writes: {}, receipt: { runId, status: run.status, balances: balances(profile), replayed: true } };
  }
  if (profile.owned < maxBundles * BUNDLE) {
    return { ...fail(CODES.INSUFFICIENT_STOCK), need: maxBundles * BUNDLE, balances: balances(profile) };
  }
  const record = { runId, kind, songId, maxBundles, status: "active", epoch: profile.epoch, startedAt: now };
  return { ok: true, writes: { run: record }, receipt: { runId, status: "active", balances: balances(profile) } };
}

function planFinish({ runId, bundles }, { profile, run, operation }, now) {
  if (!run) return fail(CODES.UNKNOWN_RUN);
  if (!isCount(bundles)) return fail(CODES.INVALID_AMOUNT);
  if (run.status === "canceled" || run.epoch !== profile.epoch) return fail(CODES.RUN_CANCELED);
  if (run.status === "settled") {
    if (run.bundles !== bundles || !operation) return fail(CODES.RUN_CONFLICT);
    return { ok: true, writes: {}, receipt: { ...operation.receipt, replayed: true } };
  }
  const gifts = bundles * BUNDLE;
  let next;
  if (run.kind === "punch") {
    next = bump(profile, { owned: profile.owned + gifts, earnedBundles: profile.earnedBundles + bundles });
  } else {
    if (bundles > run.maxBundles) return fail(CODES.INVALID_AMOUNT);
    if (profile.owned < gifts) return { ...fail(CODES.INSUFFICIENT_STOCK), balances: balances(profile) };
    next = bump(profile, { owned: profile.owned - gifts, ready: profile.ready + gifts });
  }
  const receipt = { operationId: "finish/" + runId, kind: run.kind, runId, songId: run.songId, bundles, gifts,
    before: balances(profile), balances: balances(next), revision: next.revision, at: now };
  return {
    ok: true,
    writes: {
      profile: next,
      run: { ...run, status: "settled", bundles, settledAt: now },
      operation: { operationId: receipt.operationId, kind: "finish", args: { runId, bundles }, receipt },
    },
    receipt,
  };
}

function planCancel({ runId }, { profile, run }, now) {
  if (!run) return fail(CODES.UNKNOWN_RUN);
  if (run.status === "settled") return fail(CODES.RUN_CONFLICT);
  if (run.status === "canceled") return { ok: true, writes: {}, receipt: { runId, status: "canceled", replayed: true } };
  return { ok: true, writes: { run: { ...run, status: "canceled", canceledAt: now } },
    receipt: { runId, status: "canceled", balances: balances(profile) } };
}

function planDispatch(command, { profile, operation, delivery }, now) {
  const { operationId, areaId, amount, target } = command;
  const cohortId = command.cohortId ?? "child";
  if (typeof operationId !== "string" || !operationId || typeof areaId !== "string" || !areaId) return fail(CODES.INVALID_AMOUNT);
  const args = { areaId, cohortId, amount, target };
  if (operation) {
    const same = Object.entries(args).every(([key, value]) => operation.args[key] === value);
    return same ? { ok: true, writes: {}, receipt: { ...operation.receipt, replayed: true } } : fail(CODES.OPERATION_CONFLICT);
  }
  if (!COHORTS.includes(cohortId) || !profile.unlocked.includes(cohortId)) return fail(CODES.LOCKED_COHORT);
  if (!Number.isSafeInteger(amount) || amount < 1 || !Number.isSafeInteger(target) || target < 1) return fail(CODES.INVALID_AMOUNT);
  const sent = delivery?.sent ?? 0;
  if (sent + amount > target) return { ...fail(CODES.OVER_TARGET), limit: Math.max(0, target - sent) };
  if (amount > profile.ready) return { ...fail(CODES.INSUFFICIENT_STOCK), limit: profile.ready };
  const nextSent = sent + amount;
  const completedNow = nextSent === target;
  const completed = { ...profile.completed, [cohortId]: (profile.completed[cohortId] ?? 0) + (completedNow ? 1 : 0) };
  let unlocked = profile.unlocked;
  const unlocking = cohortId === "child" && completedNow && completed.child === AREA_COUNT;
  if (unlocking) unlocked = [...COHORTS];
  const next = bump(profile, { ready: profile.ready - amount, dispatched: profile.dispatched + amount, completed, unlocked });
  const receipt = { operationId, kind: "dispatch", areaId, cohortId, amount, sent: nextSent, target,
    firstArrival: sent === 0, completed: completedNow, unlocked: unlocking,
    before: balances(profile), balances: balances(next), revision: next.revision, at: now };
  return {
    ok: true,
    writes: {
      profile: next,
      delivery: { key: deliveryKey(areaId, cohortId), areaId, cohortId, sent: nextSent, updatedAt: now },
      operation: { operationId, kind: "dispatch", args, receipt },
    },
    receipt,
  };
}

export function summarize(profile) {
  if (!profile) return null;
  return { ...balances(profile), earnedBundles: profile.earnedBundles, revision: profile.revision,
    completedChild: profile.completed.child ?? 0, unlocked: [...profile.unlocked], epoch: profile.epoch };
}

export function newId(prefix = "op") {
  const random = globalThis.crypto?.randomUUID?.() ?? Math.random().toString(36).slice(2) + Date.now().toString(36);
  return prefix + "-" + random;
}
