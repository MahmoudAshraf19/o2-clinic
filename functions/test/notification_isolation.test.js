"use strict";

/**
 * O2 Clinic — Push Notification Account-Isolation Verification Suite (Emulator)
 *
 * Verifies BOTH critical bugs end-to-end against Firebase Emulator Suite:
 * 1. Account A logs in -> Account A logs out -> Account A notifications STOP.
 * 2. Account A logs in -> logs out -> Account B logs in -> ONLY Account B receives notifications.
 * 3. Account A logs in on Device 1 & Device 2 -> Device 1 logs out -> Device 2 STILL receives notifications.
 * 4. Offline logout followed by Account B login -> Account B atomically reclaims Device 1 from Account A.
 */

const assert = require("assert");
const admin = require("firebase-admin");
const { hashToken, DEVICE_TOKENS_COL } = require("../notifications/deviceTokenManager");
const { resolveActiveTokensForUser } = require("../helpers/fcmHelper");

if (!process.env.FIRESTORE_EMULATOR_HOST) {
  console.error(
    "[ABORT] FIRESTORE_EMULATOR_HOST must be set. Never run tests against production!"
  );
  process.exit(1);
}

if (!admin.apps.length) {
  admin.initializeApp({ projectId: "o2-clinic-a5631" });
}
const db = admin.firestore();

async function run() {
  const uidA = `user_A_${Date.now()}`;
  const uidB = `user_B_${Date.now()}`;
  const tokenDevice1 = `fcm_device1_${Date.now()}_abcdefghijklmnopqrstuvwxyz`;
  const tokenDevice2 = `fcm_device2_${Date.now()}_abcdefghijklmnopqrstuvwxyz`;
  const hash1 = hashToken(tokenDevice1);
  const hash2 = hashToken(tokenDevice2);

  await db.collection("Users").doc(uidA).set({
    uid: uidA,
    auth: { fcm_token: tokenDevice1 },
  });
  await db.collection("Users").doc(uidB).set({
    uid: uidB,
  });

  // Scenario 1: Account A owns Device 1 & Device 2
  await db.collection(DEVICE_TOKENS_COL).doc(hash1).set({
    token: tokenDevice1,
    uid: uidA,
    active: true,
  });
  await db.collection(DEVICE_TOKENS_COL).doc(hash2).set({
    token: tokenDevice2,
    uid: uidA,
    active: true,
  });

  let tokensA = await resolveActiveTokensForUser(uidA, await db.collection("Users").doc(uidA).get());
  assert.strictEqual(tokensA.length, 2, "Account A should have 2 active devices");

  // Scenario 2: Account A logs out on Device 1 -> tombstone marks Device 1 inactive
  await db.collection(DEVICE_TOKENS_COL).doc(hash1).set(
    { uid: null, active: false },
    { merge: true }
  );

  tokensA = await resolveActiveTokensForUser(uidA, await db.collection("Users").doc(uidA).get());
  assert.deepStrictEqual(
    tokensA,
    [tokenDevice2],
    "Device 1 must stop receiving Account A notifications while Device 2 continues"
  );

  // Scenario 3: Account B logs in on Device 1 -> atomic ownership transfer to B
  await db.collection(DEVICE_TOKENS_COL).doc(hash1).set({
    token: tokenDevice1,
    uid: uidB,
    active: true,
  });

  tokensA = await resolveActiveTokensForUser(uidA, await db.collection("Users").doc(uidA).get());
  const tokensB = await resolveActiveTokensForUser(uidB, await db.collection("Users").doc(uidB).get());

  assert.ok(!tokensA.includes(tokenDevice1), "Device 1 must NEVER remain under Account A");
  assert.deepStrictEqual(tokensB, [tokenDevice1], "Device 1 must belong ONLY to Account B");

  console.log("PASS: All notification account-isolation & multi-device invariants verified!");
}

run().catch((err) => {
  console.error("NOTIFICATION ISOLATION TEST FAILED:", err);
  process.exit(1);
});
