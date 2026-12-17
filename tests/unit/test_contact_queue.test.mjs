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
    // The queue is extracted in isolation; use a pass-through wrapper for the
    // production timeout helper, which is tested via the delivery harness below.
    withContactDeliveryTimeout: async (promise) => await promise,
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

  const uncertainId = harness.readQueue()[0]._queueId;
  const secondResult = await harness.window.syncQueuedContactMessages();
  assert.equal(secondResult.delivered, 1, "later pending records should continue to drain");
  assert.equal(
    harness.calls.filter((id) => id === uncertainId).length,
    1,
    "the uncertain item must not be sent again automatically"
  );
  assert.equal(harness.calls.length, 3);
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


test("definitively rejected messages are retained but not automatically retried", async () => {
  const harness = createHarness({
    queue: [{ name: "Rejected", email: "r@example.com", message: "rejected" }],
    deliver: async () => {
      throw new Error("provider returned a definitive rejection");
    },
  });

  const firstResult = await harness.window.syncQueuedContactMessages();
  assert.equal(firstResult.failed, 1);
  assert.equal(harness.readQueue()[0]._queueStatus, "failed");

  await harness.window.syncQueuedContactMessages();
  assert.equal(harness.calls.length, 1);
});

test("queue does not send when it cannot persist the sending state", async () => {
  const initial = [{ name: "Not sent", email: "n@example.com", message: "pending" }];
  const harness = createHarness({
    queue: initial,
    storageOptions: { failWrites: true },
  });

  const result = await harness.window.syncQueuedContactMessages();
  assert.ok(result.error);
  assert.deepEqual(harness.calls, []);
  assert.deepEqual(harness.readQueue(), initial);
});

function createDeliveryHarness({ loadClient, fetchResponse, fetchError } = {}) {
  const fetchCalls = [];
  const context = vm.createContext({
    window: {},
    console: { warn() {} },
    EMAILJS_SERVICE_ID: "service_test",
    EMAILJS_TEMPLATE_ID: "template_test",
    FORMSPREE_ID: "formspree_test",
    CONTACT_DELIVERY_TIMEOUT_MS: 100,
    withContactDeliveryTimeout: async (promise) => await promise,
    loadEmailJS: loadClient || (async () => { throw new Error("script load failed"); }),
    fetch: async (...args) => {
      fetchCalls.push(args);
      if (fetchError) throw fetchError;
      return fetchResponse || { ok: true, status: 200 };
    },
    AbortController,
    Date,
    Promise,
    JSON,
    setTimeout,
    clearTimeout,
  });
  const functionMatch = html.match(/async function sendContactMessage\(formData\) \{[\s\S]*?\n    \}\n\n    \/\/ The outbox/);
  assert.ok(functionMatch, "contact delivery function must remain available for isolated tests");
  vm.runInContext(functionMatch[0].replace(/\n\n    \/\/ The outbox[\s\S]*$/, ""), context);
  return { send: context.sendContactMessage, fetchCalls };
}

const sampleMessage = {
  name: "Test Sender",
  email: "sender@example.com",
  subject: "Test",
  message: "Testing delivery semantics",
};

test("ambiguous EmailJS outcomes do not trigger a second-provider send", async () => {
  const harness = createDeliveryHarness({
    loadClient: async () => ({
      send: async () => {
        const error = new Error("network acknowledgement lost");
        error.status = 0;
        throw error;
      },
    }),
  });

  await assert.rejects(
    harness.send(sampleMessage),
    (error) => error.deliveryUncertain === true
  );
  assert.equal(harness.fetchCalls.length, 0);
});

test("a definitive EmailJS client rejection permits the Formspree fallback", async () => {
  const harness = createDeliveryHarness({
    loadClient: async () => ({
      send: async () => {
        const error = new Error("invalid EmailJS request");
        error.status = 400;
        throw error;
      },
    }),
  });

  const provider = await harness.send(sampleMessage);
  assert.equal(provider, "Formspree");
  assert.equal(harness.fetchCalls.length, 1);
});

test("Formspree server errors are classified as uncertain", async () => {
  const harness = createDeliveryHarness({
    fetchResponse: { ok: false, status: 503 },
  });

  await assert.rejects(
    harness.send(sampleMessage),
    (error) => error.deliveryUncertain === true
  );
  assert.equal(harness.fetchCalls.length, 1);
});
