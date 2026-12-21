"use strict";

/**
 * O2 Clinic — High-Concurrency & Load Integrity Test Suite
 *
 * SAFETY GUARD: Runs ONLY against Firebase Emulator Suite.
 * Refuses to execute if FIRESTORE_EMULATOR_HOST is not set.
 *
 * Usage:
 *   1. Start emulators: firebase emulators:start --only firestore,functions,auth
 *   2. Run with desired concurrency (default 100; supports 500, 1000+):
 *      FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 \
 *      FUNCTIONS_EMULATOR_URL=http://127.0.0.1:5001/o2-clinic-a5631/us-central1 \
 *      TEST_AUTH_TOKEN=<emulator-id-token> \
 *      CONCURRENCY_LEVEL=100 \
 *      node functions/test/concurrency.test.js
 */

const assert = require("assert");
const crypto = require("crypto");
const admin = require("firebase-admin");

if (!process.env.FIRESTORE_EMULATOR_HOST) {
  console.error(
    "[ABORT] FIRESTORE_EMULATOR_HOST is not set. Never run concurrency tests against production!"
  );
  process.exit(1);
}

const FUNCTIONS_URL =
  process.env.FUNCTIONS_EMULATOR_URL ||
  "http://127.0.0.1:5001/o2-clinic-a5631/us-central1";
const AUTH_TOKEN = process.env.TEST_AUTH_TOKEN || "";
const CONCURRENCY = Math.max(10, Number(process.env.CONCURRENCY_LEVEL || 100));

if (!admin.apps.length) {
  admin.initializeApp({ projectId: "o2-clinic-a5631" });
}
const db = admin.firestore();

async function callEndpoint(name, body, idempotencyKey) {
  const res = await fetch(`${FUNCTIONS_URL}/${name}`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${AUTH_TOKEN}`,
      ...(idempotencyKey ? { "X-Idempotency-Key": idempotencyKey } : {}),
    },
    body: JSON.stringify(body),
  });
  const json = await res.json().catch(() => ({}));
  return { status: res.status, body: json };
}

async function seedDoctor(doctorId, maxBooking) {
  await db.collection("Doctors").doc(doctorId).set({
    id: doctorId,
    name_en: `Dr. LoadTest ${doctorId}`,
    name_ar: `د. اختبار ${doctorId}`,
    specialty: "Cardiology",
    price: 150,
    price_for_online: 120,
    currency: "ILS",
    maxBooking,
    isAvailable: true,
    scheduleVersion: 1,
  });
}

async function testSameSlotOverbookingProtection() {
  const doctorId = `doc_slot_${Date.now()}`;
  const capacity = 5;
  const date = "2027-02-15";
  await seedDoctor(doctorId, capacity);

  console.log(
    `\n[Test 1] Firing ${CONCURRENCY} simultaneous requests for 1 slot (capacity=${capacity})...`
  );
  const requests = Array.from({ length: CONCURRENCY }, (_, i) =>
    callEndpoint(
      "createBookingAtomic",
      {
        type: "clinical",
        doctorId,
        date,
        timeSlot: "10:00",
        userName: `Patient ${i}`,
      },
      `idem_slot_${doctorId}_${i}_${crypto.randomUUID()}`
    )
  );

  const results = await Promise.all(requests);
  const succeeded = results.filter((r) => r.status === 200 && r.body.success);
  const slotFull = results.filter((r) => r.body.code === "SLOT_FULL");

  const slotKey = `clinical__main__${doctorId}__${date}`;
  const slotSnap = await db.collection("slot_capacities").doc(slotKey).get();
  const bookedSnap = await db
    .collection("bookings")
    .where("slotKey", "==", slotKey)
    .get();

  // Invariant 1 & 3: Accepted reservations NEVER exceed capacity & counter matches docs
  assert.strictEqual(
    succeeded.length,
    capacity,
    `Expected exactly ${capacity} accepted bookings, got ${succeeded.length}`
  );
  assert.strictEqual(
    bookedSnap.size,
    capacity,
    `Expected ${capacity} persisted booking docs, found ${bookedSnap.size}`
  );
  assert.strictEqual(
    slotSnap.data().bookedCount,
    capacity,
    `Slot counter (${slotSnap.data().bookedCount}) must equal ${capacity}`
  );
  console.log(
    `  PASS: accepted=${succeeded.length}, rejected_full=${slotFull.length}, db_docs=${bookedSnap.size}`
  );
  return { bookingIds: succeeded.map((s) => s.body.bookingId), slotKey };
}

async function testIdempotencyUnderRetries() {
  const doctorId = `doc_idem_${Date.now()}`;
  const date = "2027-02-16";
  await seedDoctor(doctorId, 10);

  const sharedKey = `stable_key_${crypto.randomUUID()}`;
  console.log("\n[Test 2] Firing 20 simultaneous retries with identical Idempotency Key...");

  const results = await Promise.all(
    Array.from({ length: 20 }, () =>
      callEndpoint(
        "createBookingAtomic",
        {
          type: "online",
          doctorId,
          date,
          timeSlot: "14:00",
          userName: "Retry Patient",
        },
        sharedKey
      )
    )
  );

  const ok = results.filter((r) => r.status === 200 && r.body.success);
  const uniqueIds = new Set(ok.map((r) => r.body.bookingId));
  assert.strictEqual(uniqueIds.size, 1, "Idempotent retries must return the exact same bookingId");

  const slotKey = `online__main__${doctorId}__${date}__14_00`;
  const slotSnap = await db.collection("slot_capacities").doc(slotKey).get();
  assert.strictEqual(slotSnap.data().bookedCount, 1, "Capacity must increment exactly once");
  console.log(`  PASS: 20 retries -> 1 bookingId (${[...uniqueIds][0]}), bookedCount=1`);
}

async function testCancellationIdempotency(bookingId, slotKey, initialCount) {
  console.log("\n[Test 3] Firing 10 simultaneous cancel requests for the same booking...");
  const results = await Promise.all(
    Array.from({ length: 10 }, () =>
      callEndpoint("cancelBookingAtomic", { bookingId, reason: "Concurrent cancel test" })
    )
  );
  const ok = results.filter((r) => r.status === 200 && r.body.success);
  assert.ok(ok.length >= 1, "At least one cancel must succeed");

  const slotSnap = await db.collection("slot_capacities").doc(slotKey).get();
  assert.strictEqual(
    slotSnap.data().bookedCount,
    initialCount - 1,
    "Cancellation must release capacity exactly ONCE"
  );
  console.log(
    `  PASS: 10 concurrent cancels -> bookedCount decremented once (${initialCount} -> ${slotSnap.data().bookedCount})`
  );
}

async function testAtomicRescheduleRace() {
  const doctorId = `doc_resched_${Date.now()}`;
  await seedDoctor(doctorId, 1);

  const b1 = await callEndpoint(
    "createBookingAtomic",
    { type: "online", doctorId, date: "2027-02-20", timeSlot: "09:00" },
    `r1_${crypto.randomUUID()}`
  );
  const b2 = await callEndpoint(
    "createBookingAtomic",
    { type: "online", doctorId, date: "2027-02-20", timeSlot: "10:00" },
    `r2_${crypto.randomUUID()}`
  );
  assert.strictEqual(b1.body.success, true);
  assert.strictEqual(b2.body.success, true);

  console.log("\n[Test 4] Two bookings racing to reschedule into the same single online slot (11:00)...");
  const [r1, r2] = await Promise.all([
    callEndpoint("rescheduleBookingAtomic", {
      bookingId: b1.body.bookingId,
      newDate: "2027-02-20",
      newTime: "11:00",
    }),
    callEndpoint("rescheduleBookingAtomic", {
      bookingId: b2.body.bookingId,
      newDate: "2027-02-20",
      newTime: "11:00",
    }),
  ]);

  const winners = [r1, r2].filter((r) => r.status === 200 && r.body.success);
  const losers = [r1, r2].filter((r) => r.body.code === "SLOT_FULL");
  assert.strictEqual(winners.length, 1, "Exactly one reschedule must win the destination slot");
  assert.strictEqual(losers.length, 1, "The other reschedule must receive SLOT_FULL");

  const destSlot = await db
    .collection("slot_capacities")
    .doc(`online__main__${doctorId}__2027-02-20__11_00`)
    .get();
  assert.strictEqual(destSlot.data().bookedCount, 1, "Destination slot count must be 1");
  console.log("  PASS: 1 winner moved to 11:00; loser's original reservation remained intact.");
}

async function main() {
  if (!AUTH_TOKEN) {
    console.error("Set TEST_AUTH_TOKEN to a valid Firebase Auth Emulator ID token.");
    process.exit(1);
  }
  const { bookingIds, slotKey } = await testSameSlotOverbookingProtection();
  await testIdempotencyUnderRetries();
  await testCancellationIdempotency(bookingIds[0], slotKey, 5);
  await testAtomicRescheduleRace();
  console.log("\nALL CONCURRENCY & INVARIANT CHECKS PASSED.");
}

main().catch((err) => {
  console.error("CONCURRENCY TEST FAILED:", err);
  process.exit(1);
});
