import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import vm from "node:vm";

const html = readFileSync(new URL("../../contact.html", import.meta.url), "utf8");
const match = html.match(/\/\* CONTACT_QUEUE_TESTABLE_BEGIN \*\/([\s\S]*?)\/\* CONTACT_QUEUE_TESTABLE_END \*\//);
assert.ok(match, "contact.html must expose the marked queue implementation for regression tests");
const queueSource = match[1];

function createHarness({ queue = [], online = true, deliver, storageOptions = {} } = {}) {
  let stored = JSON.stringify(queue);
  const listeners = {};
  const calls = [];
  const localStorage = {
    getItem() {
      if (storageOptions.failReads) throw new Error("storage read failed");
      return stored;
    },
    setItem(_key, value) {
      if (storageOptions.failWrites) throw new Error("storage write failed");
      stored = String(value);
    },
  };
  const window = {
    addEventListener(type, callback) {
      (listeners[type] ||= []).push(callback);
    },
  };
  const navigator = { onLine: online };
  const context = vm.createContext({
    window,
    navigator,
    localStorage,
    console: { warn() {} },
    Date,
    Math,
    Promise,
    setTimeout,
    clearTimeout,
  });

  vm.runInContext(queueSource, context, { filename: "contact-queue.js" });
  window.deliverContactMessage = async (entry) => {
    calls.push(entry._queueId || entry.name);
    if (deliver) return deliver(entry);
    return "EmailJS";
  };

  function readQueue() {
    return stored ? JSON.parse(stored) : [];
  }

  return { window, navigator, listeners, calls, localStorage, readQueue, getRaw: () => stored };
}

test("offline queue confirms persistence before reporting success", () => {
  const harness = createHarness({ online: false });
  const saved = harness.window.queueOfflineContactMessage({
    name: "Ada",
    email: "ada@example.com",
    subject: "Research",
    message: "Hello",
  });

  assert.equal(saved, true);
  const queue = harness.readQueue();
  assert.equal(queue.length, 1);
  assert.equal(queue[0]._queueStatus, "pending");
  assert.ok(queue[0]._queueId);
  assert.ok(queue[0]._queuedAt);
});

test("queue does not claim a message was saved when storage writes fail", () => {
  const harness = createHarness({ online: false, storageOptions: { failWrites: true } });
  assert.equal(harness.window.queueOfflineContactMessage({
    name: "Ada",
    email: "ada@example.com",
    message: "Hello",
  }), false);
});

test("acknowledged items are removed individually and ambiguous failures are retained", async () => {
  const harness = createHarness({
    queue: [
      { name: "A", email: "a@example.com", message: "one" },
      { name: "B", email: "b@example.com", message: "two" },
      { name: "C", email: "c@example.com", message: "three" },
    ],
    deliver: async (entry) => {
      if (entry.name === "B") {
        const error = new Error("provider acknowledgement lost");
        error.deliveryUncertain = true;
        throw error;
      }
      return "EmailJS";
    },
  });

  const result = await harness.window.syncQueuedContactMessages();
  assert.equal(result.delivered, 1);
  assert.equal(result.uncertain, 1);
  assert.equal(result.pending, 1);
  assert.deepEqual(harness.readQueue().map((entry) => entry.name), ["B", "C"]);
  assert.equal(harness.readQueue()[0]._queueStatus, "uncertain");
  assert.equal(harness.readQueue()[1]._queueStatus, "pending");

  await harness.window.syncQueuedContactMessages();
  assert.equal(harness.calls.length, 2, "uncertain items must not be sent again automatically");
});

test("an interrupted sending record is recovered as uncertain, not resent", async () => {
  const harness = createHarness({
    queue: [{
      name: "Interrupted",
      email: "i@example.com",
      message: "possibly accepted",
      _queueId: "known-id",
      _queueStatus: "sending",
    }],
  });

  const result = await harness.window.syncQueuedContactMessages();
  assert.equal(result.delivered, 0);
  assert.equal(result.uncertain, 1);
  assert.deepEqual(harness.calls, []);
  assert.equal(harness.readQueue()[0]._queueStatus, "uncertain");
});

test("concurrent sync calls share one in-flight delivery operation", async () => {
  let release;
  const gate = new Promise((resolve) => { release = resolve; });
  const harness = createHarness({
    queue: [{ name: "Once", email: "once@example.com", message: "one" }],
    deliver: async () => {
      await gate;
      return "EmailJS";
    },
  });

  const first = harness.window.syncQueuedContactMessages();
  const second = harness.window.syncQueuedContactMessages();
  await Promise.resolve();
  assert.equal(harness.calls.length, 1);
  release();
  const [firstResult, secondResult] = await Promise.all([first, second]);
  assert.equal(firstResult.delivered, 1);
  assert.equal(secondResult.delivered, 1);
  assert.equal(harness.calls.length, 1);
});

test("malformed persisted queues are left untouched and never sent", async () => {
  const harness = createHarness({ queue: ["not-a-message"] });
  const before = harness.getRaw();
  const result = await harness.window.syncQueuedContactMessages();
  assert.ok(result.error);
  assert.equal(harness.getRaw(), before);
  assert.deepEqual(harness.calls, []);
});
