"use strict";

const crypto = require("crypto");
const admin = require("firebase-admin");

if (!admin.apps.length) {
  admin.initializeApp();
}

const SUPPORTED_LANGS = ["en", "ar", "he"];
const DEVICE_TOKENS_COL = "device_tokens";

function hashToken(token) {
  return crypto.createHash("sha256").update(String(token).trim()).digest("hex");
}

/**
 * Resolves the recipient's saved app language from Firestore user/doctor data.
 * Supports both string (`language: "ar"`) and nested object (`settings.language.slug`).
 */
function resolveUserLang(userData) {
  const raw =
    (typeof userData?.language === "string" ? userData.language : null) ||
    userData?.language?.slug ||
    userData?.settings?.language?.slug ||
    userData?.lang ||
    "en";
  return SUPPORTED_LANGS.includes(raw) ? raw : "en";
}

function resolveLocalizedText(mapOrStr, lang) {
  if (!mapOrStr) return "";
  if (typeof mapOrStr === "string") return mapOrStr;
  return mapOrStr[lang] || mapOrStr["en"] || mapOrStr["ar"] || mapOrStr["he"] || "";
}

function isNotificationAllowed(userData, type) {
  if (userData?.isBlocked === true || userData?.isDeleted === true) {
    return false;
  }
  const notifSettings = userData?.settings?.notifications;
  if (!notifSettings) return true;
  if (notifSettings.allow_push === false || notifSettings.enabled === false) {
    return false;
  }
  if (
    (type === "booking" ||
      type === "booking_confirmation" ||
      type === "reminder") &&
    notifSettings.appointments === false
  ) {
    return false;
  }
  return true;
}

function buildLocalizedDataPayload(
  notificationData,
  notificationId,
  stringifiedData,
  targetUserId = ""
) {
  const data = {
    ...stringifiedData,
    notificationId: String(notificationId || ""),
    type: String(notificationData.type || ""),
    ...(targetUserId ? { targetUserId: String(targetUserId) } : {}),
  };
  for (const lang of SUPPORTED_LANGS) {
    const t = notificationData.title?.[lang];
    const b = notificationData.body?.[lang];
    if (typeof t === "string" && t.length > 0) data[`title_${lang}`] = t;
    if (typeof b === "string" && b.length > 0) data[`body_${lang}`] = b;
  }
  return data;
}

async function findUserDoc(userId) {
  const db = admin.firestore();
  let userDoc = await db.collection("Users").doc(userId).get();

  if (!userDoc.exists) {
    const usersSnapshot = await db
      .collection("Users")
      .where("uid", "==", userId)
      .limit(1)
      .get();
    if (!usersSnapshot.empty) userDoc = usersSnapshot.docs[0];
  }

  if (!userDoc.exists) {
    userDoc = await db.collection("Doctors").doc(userId).get();
    if (!userDoc.exists) {
      const doctorsSnapshot = await db
        .collection("Doctors")
        .where("auth_uid", "==", userId)
        .limit(1)
        .get();
      if (!doctorsSnapshot.empty) userDoc = doctorsSnapshot.docs[0];
    }
  }

  return userDoc && userDoc.exists ? userDoc : null;
}

/**
 * Resolves ALL active, verified device FCM tokens currently owned by [targetUid].
 *
 * - Primary source of truth: `device_tokens` where `uid == targetUid` and `active == true`.
 *   Supports multiple devices per user and guarantees strict 1-account-per-device isolation.
 * - Backward-compatible legacy fallback: only used if `device_tokens` has NO record
 *   claiming that legacy token as logged-out (`active == false`) or owned by another user.
 */
async function resolveActiveTokensForUser(targetUid, userDoc) {
  const db = admin.firestore();
  const tokenSet = new Set();

  const authUid =
    userDoc?.data()?.uid || userDoc?.data()?.auth_uid || targetUid;

  const snap = await db
    .collection(DEVICE_TOKENS_COL)
    .where("uid", "==", authUid)
    .where("active", "==", true)
    .limit(20)
    .get();

  for (const d of snap.docs) {
    const t = d.data()?.token;
    if (typeof t === "string" && t.trim().length >= 20) {
      tokenSet.add(t.trim());
    }
  }

  // Safe legacy fallback for older app versions not yet calling registerDeviceToken
  if (tokenSet.size === 0 && userDoc) {
    const userData = userDoc.data() || {};
    const legacyToken = String(
      userData?.auth?.fcm_token || userData?.fcmToken || ""
    ).trim();
    if (legacyToken.length >= 20) {
      const regSnap = await db
        .collection(DEVICE_TOKENS_COL)
        .doc(hashToken(legacyToken))
        .get();
      // Only allow legacy token if it has NOT been explicitly unregistered or claimed by another account
      if (!regSnap.exists) {
        tokenSet.add(legacyToken);
      } else {
        const reg = regSnap.data() || {};
        if (reg.active === true && reg.uid === authUid) {
          tokenSet.add(legacyToken);
        }
      }
    }
  }

  return Array.from(tokenSet);
}

async function clearStaleToken(token, userDoc) {
  const db = admin.firestore();
  try {
    await db
      .collection(DEVICE_TOKENS_COL)
      .doc(hashToken(token))
      .delete();
  } catch (_) {}

  if (!userDoc) return;
  try {
    const userData = userDoc.data() || {};
    if (userData?.auth?.fcm_token === token) {
      await userDoc.ref.update({
        "auth.fcm_token": admin.firestore.FieldValue.delete(),
      });
    } else if (userData?.fcmToken === token) {
      await userDoc.ref.update({
        fcmToken: admin.firestore.FieldValue.delete(),
      });
    }
  } catch (e) {
    console.warn("Failed to clear stale legacy FCM token:", e);
  }
}

async function sendToUserDevices(uid, notificationData, notificationId, stringifiedData) {
  const userDoc = await findUserDoc(uid);
  if (!userDoc) return false;

  const userData = userDoc.data();
  if (!isNotificationAllowed(userData, notificationData.type)) {
    return false;
  }

  const authUid = userData?.uid || userData?.auth_uid || uid;
  const tokens = await resolveActiveTokensForUser(authUid, userDoc);
  if (tokens.length === 0) return false;

  const lang = resolveUserLang(userData);
  const title = resolveLocalizedText(notificationData.title, lang);
  const body = resolveLocalizedText(notificationData.body, lang);
  const dataPayload = buildLocalizedDataPayload(
    notificationData,
    notificationId,
    stringifiedData,
    authUid
  );

  let badgeCount;
  try {
    const unreadSnap = await admin
      .firestore()
      .collection("notifications")
      .where("userId", "==", authUid)
      .where("status.read", "==", false)
      .count()
      .get();
    badgeCount = Number(unreadSnap.data().count || 0) + 1;
  } catch (_) {
    badgeCount = undefined;
  }

  const apsPayload = {
    sound: "notification.caf",
    "mutable-content": 1,
  };
  if (typeof badgeCount === "number" && badgeCount > 0) {
    apsPayload.badge = badgeCount;
  }

  const response = await admin.messaging().sendEachForMulticast({
    tokens,
    notification: { title, body },
    android: {
      priority: "high",
      ttl: 2419200000,
      notification: {
        sound: "notification",
        channelId: "custom_sound_channel_1",
      },
    },
    apns: {
      headers: { "apns-priority": "10" },
      payload: {
        aps: apsPayload,
      },
    },
    data: dataPayload,
  });

  // Clean up any stale/unregistered tokens automatically
  const cleanups = [];
  response.responses.forEach((resp, idx) => {
    if (!resp.success) {
      const code = resp.error?.code || "";
      if (
        code === "messaging/registration-token-not-registered" ||
        code === "messaging/invalid-registration-token"
      ) {
        cleanups.push(clearStaleToken(tokens[idx], userDoc));
      }
    }
  });
  if (cleanups.length > 0) {
    await Promise.allSettled(cleanups);
  }

  return response.successCount > 0;
}

/**
 * Sends an FCM Push Notification to a user (all active owned devices),
 * selected users, or all users (localized per language topic).
 */
async function sendFCMPush(notificationData, notificationId) {
  const userId = notificationData.userId;
  if (!userId) return false;

  const stringifiedData = {};
  if (notificationData.data) {
    for (const [k, v] of Object.entries(notificationData.data)) {
      if (v !== undefined && v !== null) {
        stringifiedData[k] = String(v);
      }
    }
  }

  // Public broadcast: independent of user authentication (language topics)
  if (userId === "all") {
    const dataPayload = buildLocalizedDataPayload(
      notificationData,
      notificationId,
      stringifiedData,
      "all"
    );
    const sends = SUPPORTED_LANGS.map((lang) => {
      const title = resolveLocalizedText(notificationData.title, lang);
      const body = resolveLocalizedText(notificationData.body, lang);
      if (!title && !body) return Promise.resolve();
      return admin
        .messaging()
        .send({
          topic: `all_users_${lang}`,
          notification: { title, body },
          android: {
            priority: "high",
            ttl: 2419200000,
            notification: {
              sound: "notification",
              channelId: "custom_sound_channel_1",
            },
          },
          apns: {
            headers: { "apns-priority": "10" },
            payload: {
              aps: {
                sound: "notification.caf",
                "mutable-content": 1,
              },
            },
          },
          data: dataPayload,
        })
        .catch((err) =>
          console.error(`Broadcast topic all_users_${lang} error:`, err)
        );
    });
    await Promise.all(sends);
    return true;
  }

  // Multi-recipient selected list
  if (userId === "selected" && Array.isArray(notificationData.userIds)) {
    const uniqueIds = Array.from(new Set(notificationData.userIds.filter(Boolean)));
    const results = await Promise.allSettled(
      uniqueIds.map((uid) =>
        sendToUserDevices(uid, notificationData, notificationId, stringifiedData)
      )
    );
    return results.some((r) => r.status === "fulfilled" && r.value === true);
  }

  return sendToUserDevices(userId, notificationData, notificationId, stringifiedData);
}

module.exports = {
  sendFCMPush,
  resolveUserLang,
  resolveLocalizedText,
  resolveActiveTokensForUser,
};
