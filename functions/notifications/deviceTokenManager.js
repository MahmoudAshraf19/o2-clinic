"use strict";

const crypto = require("crypto");
const admin = require("firebase-admin");
const { onRequest } = require("firebase-functions/v2/https");

if (!admin.apps.length) {
  admin.initializeApp();
}

const REGION = "us-central1";
const DEVICE_TOKENS_COL = "device_tokens";

function hashToken(token) {
  return crypto.createHash("sha256").update(String(token).trim()).digest("hex");
}

function setCors(res) {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Methods", "POST, OPTIONS");
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
}

async function verifyAuth(req) {
  const header = req.headers.authorization || "";
  if (!header.startsWith("Bearer ")) return null;
  const idToken = header.slice(7).trim();
  if (!idToken) return null;
  try {
    const decoded = await admin.auth().verifyIdToken(idToken);
    if (decoded?.firebase?.sign_in_provider === "anonymous") return null;
    return decoded;
  } catch {
    return null;
  }
}

/**
 * Helper: removes a specific FCM token from legacy Users / Doctors documents
 * belonging to [uid], without affecting other devices of the same user.
 */
async function stripLegacyTokenForUser(db, uid, token) {
  if (!uid || !token) return;

  const [usersByUid, directUser, doctorsByUid] = await Promise.all([
    db.collection("Users").where("uid", "==", uid).limit(3).get(),
    db.collection("Users").doc(uid).get(),
    db.collection("Doctors").where("auth_uid", "==", uid).limit(2).get(),
  ]);

  const batch = db.batch();
  let writes = 0;

  const checkUserDoc = (docSnap) => {
    if (!docSnap.exists) return;
    const d = docSnap.data() || {};
    if (d.auth?.fcm_token === token) {
      batch.update(docSnap.ref, {
        "auth.fcm_token": admin.firestore.FieldValue.delete(),
      });
      writes += 1;
    }
  };

  for (const d of usersByUid.docs) checkUserDoc(d);
  checkUserDoc(directUser);

  for (const docSnap of doctorsByUid.docs) {
    const d = docSnap.data() || {};
    if (d.fcmToken === token) {
      batch.update(docSnap.ref, {
        fcmToken: admin.firestore.FieldValue.delete(),
      });
      writes += 1;
    }
  }

  if (writes > 0) {
    await batch.commit();
  }
}

/**
 * Helper: updates legacy Users / Doctors token field for [uid] for backward compatibility.
 */
async function setLegacyTokenForUser(db, uid, token) {
  if (!uid || !token) return;

  const [usersByUid, doctorsByUid] = await Promise.all([
    db.collection("Users").where("uid", "==", uid).limit(1).get(),
    db.collection("Doctors").where("auth_uid", "==", uid).limit(1).get(),
  ]);

  const batch = db.batch();
  let writes = 0;

  if (!usersByUid.empty) {
    const ref = usersByUid.docs[0].ref;
    if (usersByUid.docs[0].data()?.auth?.fcm_token !== token) {
      batch.update(ref, { "auth.fcm_token": token });
      writes += 1;
    }
  }

  if (!doctorsByUid.empty) {
    const ref = doctorsByUid.docs[0].ref;
    if (doctorsByUid.docs[0].data()?.fcmToken !== token) {
      batch.update(ref, { fcmToken: token });
      writes += 1;
    }
  }

  if (writes > 0) {
    await batch.commit();
  }
}

/**
 * Atomically binds a device FCM token to the currently authenticated user.
 *
 * Guarantees:
 * - One physical device token can NEVER belong to two accounts simultaneously.
 * - If Account A previously owned this token (even if logout happened offline),
 *   ownership transfers atomically to Account B and Account A's legacy fields are stripped.
 * - Multiple devices for the same account each have their own docId (sha256(token)).
 */
exports.registerDeviceToken = onRequest(
  { region: REGION, memory: "256MiB", maxInstances: 30, timeoutSeconds: 15 },
  async (req, res) => {
    setCors(res);
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

    const decoded = await verifyAuth(req);
    if (!decoded) {
      return res.status(401).json({ success: false, code: "UNAUTHENTICATED" });
    }

    const uid = decoded.uid;
    const token = String(req.body?.token || "").trim();
    const platform = String(req.body?.platform || "unknown").trim().slice(0, 32);

    if (token.length < 20) {
      return res.status(400).json({ success: false, code: "INVALID_TOKEN" });
    }

    const db = admin.firestore();
    const tokenHash = hashToken(token);
    const tokenRef = db.collection(DEVICE_TOKENS_COL).doc(tokenHash);

    try {
      let previousOwnerUid = null;

      await db.runTransaction(async (tx) => {
        const snap = await tx.get(tokenRef);
        if (snap.exists) {
          const prev = snap.data() || {};
          if (prev.uid && prev.uid !== uid) {
            previousOwnerUid = prev.uid;
          }
          // Skip redundant write if already bound to the exact same uid & active
          if (prev.uid === uid && prev.active === true && prev.token === token) {
            return;
          }
        }

        tx.set(tokenRef, {
          token,
          tokenHash,
          uid,
          platform,
          active: true,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      });

      // Strip legacy token from previous owner (if switched accounts) and sync current owner
      await Promise.all([
        previousOwnerUid ? stripLegacyTokenForUser(db, previousOwnerUid, token) : Promise.resolve(),
        setLegacyTokenForUser(db, uid, token),
      ]);

      return res.status(200).json({
        success: true,
        tokenHash,
        reassignedFromPreviousAccount: Boolean(previousOwnerUid),
      });
    } catch (err) {
      console.error("[registerDeviceToken] error:", err);
      return res.status(500).json({ success: false, code: "INTERNAL_ERROR" });
    }
  }
);

/**
 * Atomically detaches a device FCM token from the currently authenticated user on logout.
 *
 * Guarantees:
 * - Only removes this specific device's registration; other devices of the same
 *   account continue receiving notifications undisturbed.
 * - Marks active: false / uid: null (tombstone) so legacy fallbacks can NEVER
 *   deliver notifications to this logged-out device.
 */
exports.unregisterDeviceToken = onRequest(
  { region: REGION, memory: "256MiB", maxInstances: 30, timeoutSeconds: 15 },
  async (req, res) => {
    setCors(res);
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

    const decoded = await verifyAuth(req);
    if (!decoded) {
      return res.status(401).json({ success: false, code: "UNAUTHENTICATED" });
    }

    const uid = decoded.uid;
    const token = String(req.body?.token || "").trim();
    if (token.length < 20) {
      return res.status(400).json({ success: false, code: "INVALID_TOKEN" });
    }

    const db = admin.firestore();
    const tokenHash = hashToken(token);
    const tokenRef = db.collection(DEVICE_TOKENS_COL).doc(tokenHash);

    try {
      await db.runTransaction(async (tx) => {
        const snap = await tx.get(tokenRef);
        if (!snap.exists) {
          // Create an explicit logged-out tombstone so legacy token fallback won't fire
          tx.set(tokenRef, {
            token,
            tokenHash,
            uid: null,
            active: false,
            unregisteredAt: admin.firestore.FieldValue.serverTimestamp(),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          });
          return;
        }
        const data = snap.data() || {};
        // Only clear if owned by this user (never clobber another user's fresh login)
        if (!data.uid || data.uid === uid) {
          tx.set(
            tokenRef,
            {
              token,
              tokenHash,
              uid: null,
              active: false,
              unregisteredAt: admin.firestore.FieldValue.serverTimestamp(),
              updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            },
            { merge: true }
          );
        }
      });

      await stripLegacyTokenForUser(db, uid, token);

      return res.status(200).json({ success: true, tokenHash });
    } catch (err) {
      console.error("[unregisterDeviceToken] error:", err);
      return res.status(500).json({ success: false, code: "INTERNAL_ERROR" });
    }
  }
);

exports.hashToken = hashToken;
exports.DEVICE_TOKENS_COL = DEVICE_TOKENS_COL;
