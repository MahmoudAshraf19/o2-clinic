const admin = require("firebase-admin");

if (!admin.apps.length) {
  admin.initializeApp();
}

const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { sendFCMPush } = require("./helpers/fcmHelper");

/**
 * Triggered when a new user is created.
 * Creates a welcome notification in the 'notifications' collection.
 */
exports.sendWelcomeNotification = onDocumentCreated(
  "Users/{userId}",
  async (event) => {
    const user = event.data.data();
    // Use the actual auth uid from the document data, not the firestore auto-id
    const authUid = user.uid;

    if (!authUid) {
      console.log("[sendWelcomeNotification] User document is missing 'uid' field.");
      return;
    }

    const fullName =
      [user.first_name, user.last_name].filter(Boolean).join(" ").trim() ||
      user.name ||
      "";

    const notificationData = {
      userId: authUid,
      type: "account",
      title: {
        en: "Welcome to O2 Clinic 👋",
        ar: "مرحباً بك في O2 Clinic 👋",
        he: "ברוכים הבאים ל-O2 Clinic 👋",
      },
      body: {
        en: `Hi ${fullName || "there"}, welcome to O2 Clinic — where your health comes first 💙`,
        ar: `مرحباً ${fullName}، في O2 Clinic — حيث صحتك تأتي أولاً 💙`,
        he: `שלום ${fullName}, ברוכים הבאים ל-O2 Clinic — המקום שבו הבריאות שלך היא בעדיפות ראשונה 💙`,
      },
      data: {
        screen: "home",
      },
      priority: "high",
      status: {
        read: false,
        readAt: null,
      },
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      fcmSent: true, // Prevent onNotificationCreated from duplicating FCM
    };

    const docRef = await admin.firestore().collection("notifications").add(notificationData);
    
    // Send FCM immediately
    const success = await sendFCMPush(notificationData, docRef.id);
    if (success) {
      await docRef.update({
        "status.delivered": true,
        "status.deliveredAt": admin.firestore.FieldValue.serverTimestamp(),
      });
    }
  }
);

/**
 * Triggered when a new document is added to the 'notifications' collection.
 * Sends a push notification to the user's FCM token.
 */
exports.onNotificationCreated = onDocumentCreated(
  "notifications/{notificationId}",
  async (event) => {
    const notification = event.data.data();
    const notificationId = event.params.notificationId;

    if (!notification || notification.fcmSent === true) {
      return;
    }

    // Security guard: block unauthorized global or multi-user broadcasts
    if (
      (notification.userId === "all" || notification.userId === "selected") &&
      !notification.sentByAdmin
    ) {
      console.warn(
        `[onNotificationCreated] Blocked unverified broadcast attempt on ${notificationId}`
      );
      return;
    }

    const success = await sendFCMPush(notification, notificationId);
    if (success) {
      await event.data.ref.update({
        "status.delivered": true,
        "status.deliveredAt": admin.firestore.FieldValue.serverTimestamp(),
        id: notificationId,
      });
    }
  }
);

const { sendAppointmentReminders, onBookingCreated } = require("./booking/booking");
const {
  createBookingAtomic,
  cancelBookingAtomic,
  rescheduleBookingAtomic,
  transitionBookingStatus,
  confirmRadiologyBookingAtomic,
  adminSendNotification,
  adminUpdateDoctorSchedule,
  deleteMyAccount,
} = require("./booking/reservationEngine");
const {
  registerDeviceToken,
  unregisterDeviceToken,
} = require("./notifications/deviceTokenManager");
const {
  checkAndClaimWelcomeDiscount,
  redeemWelcomeDiscount,
  adminManageWelcomeClaim,
} = require("./welcome_discount/welcomeDiscount");
const { getDirectionsRoute } = require("./maps/directions");

exports.getDirectionsRoute = getDirectionsRoute;

exports.sendAppointmentReminders = sendAppointmentReminders;
exports.onBookingCreated = onBookingCreated;
exports.createBookingAtomic = createBookingAtomic;
exports.cancelBookingAtomic = cancelBookingAtomic;
exports.rescheduleBookingAtomic = rescheduleBookingAtomic;
exports.transitionBookingStatus = transitionBookingStatus;
exports.confirmRadiologyBookingAtomic = confirmRadiologyBookingAtomic;
exports.adminSendNotification = adminSendNotification;
exports.adminUpdateDoctorSchedule = adminUpdateDoctorSchedule;
exports.deleteMyAccount = deleteMyAccount;
exports.registerDeviceToken = registerDeviceToken;
exports.unregisterDeviceToken = unregisterDeviceToken;
exports.checkAndClaimWelcomeDiscount = checkAndClaimWelcomeDiscount;
exports.redeemWelcomeDiscount = redeemWelcomeDiscount;
exports.adminManageWelcomeClaim = adminManageWelcomeClaim;

/**
 * Helper: checks whether a chat participant is actively viewing the chat
 * (with a 30-minute staleness guard so a force-killed app never permanently
 * suppresses notifications).
 */
function isRecentlyActiveInChat(isActive, updatedAt) {
  if (isActive !== true) return false;
  if (!updatedAt) return true;
  const ms =
    typeof updatedAt.toMillis === "function"
      ? updatedAt.toMillis()
      : Number(updatedAt) || 0;
  if (!ms) return true;
  return Date.now() - ms < 5 * 60 * 1000;
}

/**
 * Helper: builds localized single-or-grouped chat notification body.
 */
function buildGroupedChatBody(senderName, unreadCount) {
  const safeSender = senderName || "O2 Clinic";
  if (unreadCount <= 1) {
    return {
      en: `You have a new message from ${safeSender}.`,
      ar: `لديك رسالة جديدة من ${safeSender}.`,
      he: `יש לך הודעה חדשה מאת ${safeSender}.`,
    };
  }
  return {
    en: `You have ${unreadCount} new messages from ${safeSender}.`,
    ar: `لديك ${unreadCount} رسائل جديدة من ${safeSender}.`,
    he: `יש לך ${unreadCount} הודעות חדשות מאת ${safeSender}.`,
  };
}

/**
 * Server-maintained unread counters + ONE grouped notification per chat room
 * for Doctor <-> Patient chats. Suppressed if the recipient is currently inside
 * that exact chat screen.
 */
exports.onDoctorChatMessageCreated = onDocumentCreated(
  "chat_doctors/{roomId}/thread/{messageId}",
  async (event) => {
    const msg = event.data?.data();
    const roomId = event.params.roomId;
    const messageId = event.params.messageId;
    if (!msg || !roomId) return;

    const db = admin.firestore();
    const roomRef = db.collection("chat_doctors").doc(roomId);
    const roomSnap = await roomRef.get();
    const roomData = roomSnap.exists ? roomSnap.data() || {} : {};

    const senderRole = String(msg.senderRole || "").toLowerCase();
    const isFromDoctor = senderRole === "doctor";

    const recipientId = isFromDoctor
      ? String(roomData.patientId || roomData.customerId || msg.receiverId || "")
      : String(roomData.doctorAuthUid || roomData.doctorId || msg.receiverId || "");

    const isRecipientActive = isFromDoctor
      ? isRecentlyActiveInChat(
          roomData.patientActiveInChat,
          roomData.patientActiveUpdatedAt
        )
      : isRecentlyActiveInChat(
          roomData.doctorActiveInChat,
          roomData.doctorActiveUpdatedAt
        );

    const update = {
      lastMessageAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    };

    if (!isRecipientActive) {
      if (isFromDoctor) {
        update.unreadByPatient = admin.firestore.FieldValue.increment(1);
      } else {
        update.unreadByDoctor = admin.firestore.FieldValue.increment(1);
      }
    }
    await roomRef.set(update, { merge: true });

    // If recipient is currently inside this chat, do NOT create/push notification.
    if (isRecipientActive || !recipientId) return;

    const prevUnread = Number(
      isFromDoctor ? roomData.unreadByPatient || 0 : roomData.unreadByDoctor || 0
    );
    const newUnread = prevUnread + 1;
    const senderName = isFromDoctor
      ? roomData.doctorName || "Doctor"
      : roomData.customerName || "Patient";
    const screen = isFromDoctor ? "doctor_chat_patient" : "doctor_chat_doctor";
    const notifDocId = `chat_${recipientId}_${roomId}`;

    const notificationData = {
      id: notifDocId,
      userId: recipientId,
      type: "message",
      title: {
        en: "New Message 💬",
        ar: "رسالة جديدة 💬",
        he: "הודעה חדשה 💬",
      },
      body: buildGroupedChatBody(senderName, newUnread),
      data: {
        chatRoomId: roomId,
        messageId: messageId || "",
        doctorId: String(roomData.doctorId || ""),
        screen,
        unreadCount: String(newUnread),
      },
      sound: "notification.mp3",
      priority: "high",
      status: {
        read: false,
        readAt: null,
      },
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      fcmSent: true,
    };

    // Send FCM first (guarded so a push error NEVER blocks saving the in-app notification).
    let success = false;
    try {
      success = await sendFCMPush(notificationData, notifDocId);
    } catch (err) {
      console.error("[onDoctorChatMessageCreated] sendFCMPush error:", err);
    }
    if (success) {
      notificationData.status.delivered = true;
      notificationData.status.deliveredAt =
        admin.firestore.FieldValue.serverTimestamp();
    }

    // Upsert ONE notification document per chat room (updates timestamp & unread count).
    await db
      .collection("notifications")
      .doc(notifDocId)
      .set(notificationData, { merge: false });
  }
);

/**
 * Server-maintained unread counters + ONE grouped notification per chat
 * for Patient <-> Support chats. Suppressed if the patient is currently inside
 * the support chat screen.
 */
exports.onSupportChatMessageCreated = onDocumentCreated(
  "support_chats/{chatId}/messages/{messageId}",
  async (event) => {
    const msg = event.data?.data();
    const chatId = event.params.chatId;
    const messageId = event.params.messageId;
    if (!msg || !chatId) return;

    const text = String(msg.text || "").trim();
    // Skip auto-generated welcome messages so they don't show as unread
    if (
      text === "__WELCOME_MESSAGE_FULL__" ||
      text === "__WELCOME_MESSAGE_SHORT__"
    ) {
      return;
    }

    const db = admin.firestore();
    const chatRef = db.collection("support_chats").doc(chatId);
    const chatSnap = await chatRef.get();
    const chatData = chatSnap.exists ? chatSnap.data() || {} : {};

    const senderRole = String(msg.senderRole || msg.sender || "").toLowerCase();
    const kind = String(msg.kind || msg.attachmentType || "text");
    const isFromSupport =
      senderRole === "admin" ||
      senderRole === "support" ||
      senderRole === "agent";

    const isPatientActive = isRecentlyActiveInChat(
      chatData.patientActiveInChat,
      chatData.patientActiveUpdatedAt
    );

    const update = {
      lastMessageAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      lastMessageKind: kind,
    };

    if (text) {
      update.lastMessage = text;
    } else if (kind === "image") {
      update.lastMessage = "__ATTACHMENT_PHOTO__";
    } else if (kind === "video") {
      update.lastMessage = "__ATTACHMENT_VIDEO__";
    } else if (kind === "voice") {
      update.lastMessage = "__ATTACHMENT_VOICE__";
    }

    if (isFromSupport) {
      if (!isPatientActive) {
        update.unreadByPatient = admin.firestore.FieldValue.increment(1);
      }
    } else {
      update.unreadBySupport = admin.firestore.FieldValue.increment(1);
    }
    await chatRef.set(update, { merge: true });

    // Only notify patient when support replies AND patient is NOT currently in the chat
    if (!isFromSupport || isPatientActive) return;

    const recipientId = String(chatData.userId || chatData.uid || chatId);
    const newUnread = Number(chatData.unreadByPatient || 0) + 1;
    const notifDocId = `chat_support_${recipientId}`;

    const notificationData = {
      id: notifDocId,
      userId: recipientId,
      type: "message",
      title: {
        en: "O2 Clinic Support 💬",
        ar: "دعم عيادة O2 💬",
        he: "תמיכת O2 Clinic 💬",
      },
      body: buildGroupedChatBody("O2 Clinic", newUnread),
      data: {
        chatRoomId: `support_${recipientId}`,
        messageId: messageId || "",
        screen: "chat",
        unreadCount: String(newUnread),
      },
      sound: "notification.mp3",
      priority: "high",
      status: {
        read: false,
        readAt: null,
      },
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      fcmSent: true,
    };

    // Send FCM first (guarded so a push error NEVER blocks saving the in-app notification).
    let success = false;
    try {
      success = await sendFCMPush(notificationData, notifDocId);
    } catch (err) {
      console.error("[onSupportChatMessageCreated] sendFCMPush error:", err);
    }
    if (success) {
      notificationData.status.delivered = true;
      notificationData.status.deliveredAt =
        admin.firestore.FieldValue.serverTimestamp();
    }

    // Upsert ONE notification document per support chat
    await db
      .collection("notifications")
      .doc(notifDocId)
      .set(notificationData, { merge: false });
  }
);

/**
 * Triggered when a new review is added to a doctor.
 * Sends a notification to the doctor.
 */
exports.onReviewCreated = onDocumentCreated(
  "Doctors/{doctorId}/reviews/{reviewId}",
  async (event) => {
    const review = event.data.data();
    const doctorId = event.params.doctorId;
    const reviewId = event.params.reviewId;

    if (!review) return;

    // Fetch the doctor document to get the correct auth_uid
    let targetUserId = doctorId;
    const doctorDoc = await admin.firestore().collection("Doctors").doc(doctorId).get();
    if (doctorDoc.exists) {
      const data = doctorDoc.data();
      if (data && data.auth_uid) {
        targetUserId = data.auth_uid;
      }
    }

    const notificationData = {
      userId: targetUserId,
      type: "review",
      title: {
        en: "New Patient Review ⭐",
        ar: "تقييم جديد من مريض ⭐",
        he: "ביקורת חדשה ממטופל ⭐",
      },
      body: {
        en: `${review.patientName || "A patient"} left a ${review.rating}-star review for you.`,
        ar: `قام ${review.patientName || "مريض"} بتقييمك بـ ${review.rating} نجوم.`,
        he: `${review.patientName || "מטופל"} השאיר לך דירוג של ${review.rating} כוכבים.`,
      },
      data: {
        reviewId: reviewId,
        screen: "doctor_reviews",
      },
      priority: "high",
      status: {
        read: false,
        readAt: null,
      },
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      fcmSent: true, // Prevent onNotificationCreated from duplicating FCM
    };

    const docRef = await admin.firestore().collection("notifications").add(notificationData);
    
    // Send FCM immediately
    const success = await sendFCMPush(notificationData, docRef.id);
    if (success) {
      await docRef.update({
        "status.delivered": true,
        "status.deliveredAt": admin.firestore.FieldValue.serverTimestamp(),
      });
    }
  }
);