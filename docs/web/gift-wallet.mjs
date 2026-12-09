// Shared gift wallet for the menu, both games and the world map.
// One readwrite transaction reads the records a command needs, applies the pure rules and writes the result.
import { newId, newProfile, plan, PROFILE_KEY, readsFor, summarize, CODES } from "./gift-wallet-core.mjs";

export const DB_NAME = "santa-gift-wallet";
const STORES = ["profile", "runs", "operations", "deliveries"];
const CHANNEL = "santa-gift-wallet";

// In-memory store with the same transaction shape. Used by tests and native tools; never as a silent fallback.
export function createMemoryStore() {
  const tables = Object.fromEntries(STORES.map(name => [name, new Map()]));
  let queue = Promise.resolve();
  return {
    tables,
    transact(step) {
      const result = queue.then(() => {
        const read = (store, key) => structuredClone(tables[store].get(key));
        const writes = [];
        const output = step({ read, write: (store, key, value) => writes.push([store, key, structuredClone(value)]) });
        for (const [store, key, value] of writes) tables[store].set(key, value);
        return output;
      });
      queue = result.catch(() => {});
      return result;
    },
    all(store) {
      return Promise.resolve([...tables[store].values()].map(value => structuredClone(value)));
    },
  };
}

function request(req) {
  return new Promise((resolve, reject) => {
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error);
  });
}

export async function createIndexedDbStore(factory = globalThis.indexedDB) {
  if (!factory) throw Object.assign(new Error("IndexedDB unavailable"), { code: CODES.SAVE_UNAVAILABLE });
  const open = factory.open(DB_NAME, 1);
  open.onupgradeneeded = () => {
    const db = open.result;
    for (const name of STORES) if (!db.objectStoreNames.contains(name)) db.createObjectStore(name);
  };
  const db = await request(open);
  db.onversionchange = () => db.close();
  return {
    // IndexedDB needs all reads issued synchronously within the transaction, so the step runs in two phases:
    // collect read keys, then compute once every read has returned.
    transact(step) {
      return new Promise((resolve, reject) => {
        const tx = db.transaction(STORES, "readwrite");
        let output;
        let failed;
        tx.oncomplete = () => (failed ? reject(failed) : resolve(output));
        tx.onerror = () => reject(tx.error);
        tx.onabort = () => reject(failed ?? tx.error ?? new Error("Transaction aborted"));
        const keys = step.keys;
        const values = {};
        let pending = keys.length;
        const finish = () => {
          try {
            output = step.compute({
              read: (store, key) => values[store + "\u0000" + key],
              write: (store, key, value) => tx.objectStore(store).put(value, key),
            });
          } catch (error) {
            failed = error;
            tx.abort();
          }
        };
        if (!pending) finish();
        for (const [store, key] of keys) {
          const req = tx.objectStore(store).get(key);
          req.onsuccess = () => {
            values[store + "\u0000" + key] = req.result;
            pending -= 1;
            if (!pending) finish();
          };
        }
      });
    },
    async all(store) {
      return request(db.transaction(store, "readonly").objectStore(store).getAll());
    },
  };
}

// Wallet API on top of a store. Results are delivered only after the transaction commits.
export function createWallet(store, { now = () => Date.now(), channel } = {}) {
  const listeners = new Set();
  const broadcast = channel === undefined && typeof BroadcastChannel === "function" ? new BroadcastChannel(CHANNEL) : channel;
  if (broadcast) broadcast.onmessage = event => listeners.forEach(listener => listener(event.data));

  function keysFor(command) {
    const reads = readsFor(command);
    const keys = [["profile", PROFILE_KEY]];
    if (reads.run) keys.push(["runs", reads.run]);
    if (reads.operation) keys.push(["operations", reads.operation]);
    if (reads.delivery) keys.push(["deliveries", reads.delivery]);
    return { reads, keys };
  }

  function run(command) {
    const { reads, keys } = keysFor(command);
    const compute = ({ read, write }) => {
      let profile = read("profile", PROFILE_KEY);
      if (!profile) {
        profile = newProfile(newId("profile"), now());
        write("profile", PROFILE_KEY, profile);
      }
      if (command.type === "summary") return { ok: true, receipt: { balances: summarize(profile) } };
      const view = {
        profile,
        run: reads.run && read("runs", reads.run),
        operation: reads.operation && read("operations", reads.operation),
        delivery: reads.delivery && read("deliveries", reads.delivery),
      };
      const result = plan(command, view, now());
      if (!result.ok) return result;
      const { writes } = result;
      if (writes.profile) write("profile", PROFILE_KEY, writes.profile);
      if (writes.run) write("runs", writes.run.runId, writes.run);
      if (writes.operation) write("operations", writes.operation.operationId, writes.operation);
      if (writes.delivery) write("deliveries", writes.delivery.key, writes.delivery);
      return { ok: true, receipt: result.receipt, summary: summarize(writes.profile ?? profile), changed: Boolean(writes.profile) };
    };
    // Memory stores accept one function; IndexedDB stores take keys up front.
    const step = Object.assign(compute, { keys, compute });
    return store.transact(step).then(result => {
      if (result.ok && result.changed) {
        const message = { type: "changed", summary: result.summary };
        listeners.forEach(listener => listener(message));
        broadcast?.postMessage(message);
      }
      return result;
    });
  }

  return {
    summary: () => run({ type: "summary" }).then(result => result.receipt.balances),
    command: run,
    startRun: options => run({ type: "startRun", runId: options.runId ?? newId("run"), ...options }),
    finishRun: (runId, bundles) => run({ type: "finishRun", runId, bundles }),
    cancelRun: runId => run({ type: "cancelRun", runId }),
    dispatch: options => run({ type: "dispatch", operationId: options.operationId ?? newId("send"), cohortId: "child", ...options }),
    async deliveries(cohortId = "child") {
      const rows = await store.all("deliveries");
      return Object.fromEntries(rows.filter(row => row.cohortId === cohortId).map(row => [row.areaId, row.sent]));
    },
    subscribe(listener) {
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
  };
}

let shared;
// Browser entry: one wallet per page, backed by IndexedDB. Rejects with SAVE_UNAVAILABLE when storage is blocked.
export function openWallet() {
  shared ??= createIndexedDbStore().then(store => createWallet(store)).catch(error => {
    shared = undefined;
    throw Object.assign(error, { code: error.code ?? CODES.SAVE_UNAVAILABLE });
  });
  return shared;
}

export const formatGifts = value => new Intl.NumberFormat("ko-KR").format(value);

// Short Korean amount for tight UI: 4,480,000 → "448만", 516,368 → "51.6만".
export function shortGifts(value) {
  if (value >= 100_000_000) return trim(value / 100_000_000) + "억";
  if (value >= 10_000) return trim(value / 10_000) + "만";
  return formatGifts(value);
}

function trim(number) {
  const fixed = number >= 100 ? Math.floor(number).toString() : (Math.floor(number * 10) / 10).toString();
  return fixed.replace(/\.0$/, "");
}
