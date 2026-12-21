"use strict";

const crypto = require("crypto");
const admin = require("firebase-admin");
const { onRequest } = require("firebase-functions/v2/https");
const { sendFCMPush } = require("../helpers/fcmHelper");

if (!admin.apps.length) {
  admin.initializeApp();
}

const REGION = "us-central1";
const MAX_TX_RETRIES = 5;
const BASE_BACKOFF_MS = 60;
const MAX_BACKOFF_MS = 1500;
const RATE_LIMIT_WINDOW_MS = 60 * 1000;
const MAX_BOOKING_REQ_PER_MIN = 20;
const MAX_GENERAL_REQ_PER_MIN = 40;
const CURRENCY_CACHE_TTL_MS = 5 * 60 * 1000;

// Warm-instance in-memory caches (zero Firestore reads/writes on hot path)
let _currencyCache = { value: "ILS", expiresAt: 0 };
const _inMemoryRateLimits = new Map();

const ALLOWED_ORIGINS = new Set([
  "https://o2-clinic.web.app",
  "https://o2-clinic-a5631.web.app",
  "http://localhost:8080",
  "http://localhost:8081",
  "http://localhost:5173",
]);

const CANONICAL_TRANSITIONS = Object.freeze({
  pending: new Set(["upcoming", "confirmed", "rejected", "cancelled"]),
  pending_price: new Set(["confirmed", "upcoming", "rejected", "cancelled"]),
  upcoming: new Set(["in_progress", "completed", "no_show", "cancelled"]),
  confirmed: new Set(["in_progress", "completed", "no_show", "cancelled"]),
  in_progress: new Set(["completed", "no_show"]),
  completed: new Set([]),
  no_show: new Set([]),
  cancelled: new Set([]),
  rejected: new Set([]),
});

const ACTIVE_RESERVED_STATUSES = new Set([
  "pending",
  "pending_price",
  "upcoming",
  "confirmed",
  "in_progress",
]);

class DomainError extends Error {
  constructor(code, message, httpStatus = 400, details = undefined) {
    super(message);
    this.code = code;
    this.httpStatus = httpStatus;
    this.details = details;
  }
}

function logMetric(payload) {
  // Structured non-PII operational telemetry
  console.log(
    JSON.stringify({
      tag: "O2_METRIC",
      ts: new Date().toISOString(),
      ...payload,
    })
  );
}

function setCors(req, res) {
  const origin = req.headers.origin;
  if (origin && ALLOWED_ORIGINS.has(origin)) {
    res.set("Access-Control-Allow-Origin", origin);
    res.set("Vary", "Origin");
  }
  res.set("Access-Control-Allow-Methods", "POST, OPTIONS");
  res.set(
    "Access-Control-Allow-Headers",
    "Content-Type, Authorization, X-Idempotency-Key, X-Firebase-AppCheck"
  );
}

async function authenticateUser(req, { allowAnonymous = false } = {}) {
  const header = req.headers.authorization || "";
  if (!header.startsWith("Bearer ")) {
    throw new DomainError("UNAUTHENTICATED", "Missing Bearer token.", 401);
  }
  const token = header.slice(7).trim();
  if (!token) {
    throw new DomainError("UNAUTHENTICATED", "Empty Bearer token.", 401);
  }
  let decoded;
  try {
    decoded = await admin.auth().verifyIdToken(token);
  } catch {
    throw new DomainError("UNAUTHENTICATED", "Invalid or expired auth token.", 401);
  }
  const provider = decoded?.firebase?.sign_in_provider;
  if (!allowAnonymous && provider === "anonymous") {
    throw new DomainError(
      "ANONYMOUS_NOT_ALLOWED",
      "A registered account is required for this operation.",
      403
    );
  }
  return decoded;
}

const DEFAULT_ROLE_PERMS_SERVER = {
  super_admin: ["*"],
  admin_manager: ["dashboard.view", "bookings.view", "doctors.view", "users.view", "services.view", "notifications.view", "chats.view", "banners.view", "discounts.view", "moderation.view", "admins.view", "roles.view", "audit.view", "analytics.view", "settings.view", "admins.manage", "roles.manage"],
  booking_manager: ["dashboard.view", "bookings.view", "bookings.edit", "bookings.export", "doctors.view", "users.view", "chats.view"],
  doctor_manager: ["dashboard.view", "doctors.view", "doctors.create", "doctors.edit", "doctors.delete", "bookings.view"],
  user_manager: ["dashboard.view", "users.view", "users.edit", "users.delete", "bookings.view", "chats.view", "moderation.view", "moderation.manage"],
  marketing_manager: ["dashboard.view", "banners.view", "banners.edit", "notifications.view", "notifications.send", "services.view", "services.edit", "discounts.view", "discounts.manage"],
  support_agent: ["dashboard.view", "chats.view", "chats.reply", "users.view", "bookings.view", "moderation.view", "moderation.manage"],
  notification_manager: ["dashboard.view", "notifications.view", "notifications.send", "users.view"],
  readonly_analyst: ["dashboard.view", "bookings.view", "doctors.view", "users.view", "services.view", "notifications.view", "chats.view", "banners.view", "discounts.view", "moderation.view", "admins.view", "roles.view", "audit.view", "analytics.view", "settings.view"],
};

async function resolveAdminProfile(db, decoded) {
  if (decoded.admin === true || decoded.role === "super_admin") {
    return { active: true, role: "super_admin", permissions: ["*"] };
  }
  const lowerSnap = await db.collection("admins").doc(decoded.uid).get();
  if (lowerSnap.exists) {
    const d = lowerSnap.data() || {};
    if (d.status === "disabled") return { active: false, role: null, permissions: [] };
    return { active: true, role: d.role || "readonly_analyst", permissions: Array.isArray(d.permissions) ? d.permissions : [] };
  }
  const upperSnap = await db.collection("Admins").doc(decoded.uid).get();
  if (upperSnap.exists) {
    const d = upperSnap.data() || {};
    if (d.status === "disabled") return { active: false, role: null, permissions: [] };
    return { active: true, role: d.role || "super_admin", permissions: Array.isArray(d.permissions) ? d.permissions : [] };
  }
  if (decoded.email && decoded.email_verified === true) {
    const snap = await db.collection("Admins").where("email", "==", decoded.email).limit(1).get();
    if (!snap.empty) {
      const d = snap.docs[0].data() || {};
      if (d.status === "disabled") return { active: false, role: null, permissions: [] };
      return { active: true, role: d.role || "super_admin", permissions: Array.isArray(d.permissions) ? d.permissions : [] };
    }
  }
  return { active: false, role: null, permissions: [] };
}

async function isAdminUser(db, decoded) {
  const p = await resolveAdminProfile(db, decoded);
  return p.active;
}

async function hasAdminPermission(db, decoded, requiredPerm) {
  const p = await resolveAdminProfile(db, decoded);
  if (!p.active) return false;
  if (p.role === "super_admin" || p.permissions.includes("*")) return true;
  if (p.role) {
    const roleDoc = await db.collection("roles").doc(String(p.role)).get();
    if (roleDoc.exists && Array.isArray(roleDoc.data()?.permissions)) {
      return roleDoc.data().permissions.includes(requiredPerm);
    }
    const fallback = DEFAULT_ROLE_PERMS_SERVER[p.role];
    if (Array.isArray(fallback)) {
      return fallback.includes(requiredPerm);
    }
  }
  return p.permissions.includes(requiredPerm);
}

function normalizeDateKey(dateInput) {
  if (!dateInput) {
    throw new DomainError("INVALID_DATE", "Appointment date is required.", 400);
  }
  if (typeof dateInput === "string" && /^\d{4}-\d{2}-\d{2}$/.test(dateInput.trim())) {
    return dateInput.trim();
  }
  const d = new Date(dateInput);
  if (Number.isNaN(d.getTime())) {
    throw new DomainError("INVALID_DATE", "Invalid appointment date format.", 400);
  }
  const y = d.getUTCFullYear();
  const m = String(d.getUTCMonth() + 1).padStart(2, "0");
  const day = String(d.getUTCDate()).padStart(2, "0");
  return `${y}-${m}-${day}`;
}

function sanitizeKeySegment(val, fallback = "default") {
  const cleaned = String(val || "")
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9_-]+/g, "_")
    .replace(/^_+|_+$/g, "");
  return cleaned || fallback;
}

/**
 * Canonical slot-scoped capacity key.
 * Eliminates doctor-level global contention by scoping locks to the exact
 * resource + branch + date (+ time slot for timed bookings).
 */
function buildSlotKey({ type, branchId, resourceId, dateKey, timeSlot }) {
  const b = sanitizeKeySegment(branchId, "main");
  const r = sanitizeKeySegment(resourceId, "unknown");
  const d = sanitizeKeySegment(dateKey, "nodate");
  const t = sanitizeKeySegment(timeSlot, "day");
  if (type === "clinical") {
    return `clinical__${b}__${r}__${d}`;
  }
  return `${sanitizeKeySegment(type, "booking")}__${b}__${r}__${d}__${t}`;
}

/**
 * Reads welcome-discount state inside an active Firestore transaction
 * when a booking that used the welcome discount is cancelled/rejected.
 * Performs ZERO Firestore reads if the booking did not use welcome discount.
 */
async function prepareWelcomeDiscountRefund(tx, db, bookingId, data) {
  const uid = data?.user?.userId || data?.userId;
  if (!uid) return null;

  const disc = data?.payment?.discount || data?.discount;
  const usedWelcome =
    disc?.source === "welcome_discount" ||
    disc?.code_id === "welcome_discount" ||
    disc?.code === "WELCOME" ||
    disc?.code === "WELCOME_DISCOUNT";
  if (!usedWelcome) return null;

  const redeemTxRef = db.collection("welcome_discount_transactions").doc(`redeem_${bookingId}`);
  const refundTxRef = db.collection("welcome_discount_transactions").doc(`refund_${bookingId}`);
  const accountRef = db.collection("welcome_account_claims").doc(uid);

  const [redeemSnap, refundSnap, accountSnap] = await Promise.all([
    tx.get(redeemTxRef),
    tx.get(refundTxRef),
    tx.get(accountRef),
  ]);

  if (refundSnap.exists || !accountSnap.exists) return null;
  const claim = accountSnap.data() || {};
  if (claim.status === "revoked") return null;

  const redeem = redeemSnap.exists ? redeemSnap.data() || {} : {};
  if (redeem.uid && redeem.uid !== uid) return null;

  const refundAmt = Number(
    redeem.discount_amount ?? disc?.discountAmount ?? disc?.amount ?? 0
  );
  if (!(refundAmt > 0)) return null;

  const restoredBalance = Math.min(
    Number(claim.initial_amount || refundAmt),
    Number(claim.remaining_balance || 0) + refundAmt
  );

  return {
    uid,
    bookingId,
    refundTxRef,
    accountRef,
    refundAmt,
    restoredBalance,
    initialAmount: Number(claim.initial_amount || 0),
  };
}

function applyWelcomeDiscountRefund(tx, refundCtx) {
  if (!refundCtx) return;
  tx.update(refundCtx.accountRef, {
    remaining_balance: refundCtx.restoredBalance,
    redeemed_amount: admin.firestore.FieldValue.increment(-refundCtx.refundAmt),
    status:
      refundCtx.restoredBalance >= refundCtx.initialAmount
        ? "available"
        : "partial",
  });
  tx.set(refundCtx.refundTxRef, {
    type: "refund",
    uid: refundCtx.uid,
    booking_id: refundCtx.bookingId,
    amount: refundCtx.refundAmt,
    remaining_after: refundCtx.restoredBalance,
    status: "completed",
    created_at: admin.firestore.FieldValue.serverTimestamp(),
  });
}

function generateBookingId(type) {
  const prefixMap = {
    clinical: "O2-SPC",
    online: "O2-ONL",
    imaging: "O2-RAD",
    radiology: "O2-RAD",
    ultrasound: "O2-ULS",
    cosmetic: "O2-COS",
    direct: "O2-DIR",
  };
  const prefix = prefixMap[type] || "O2-BKG";
  const now = new Date();
  const yy = String(now.getUTCFullYear()).slice(-2);
  const mm = String(now.getUTCMonth() + 1).padStart(2, "0");
  const dd = String(now.getUTCDate()).padStart(2, "0");
  const rand = crypto.randomBytes(3).toString("hex").toUpperCase();
  return `${prefix}-${yy}${mm}${dd}-${rand}`;
}

function isRetryableFirestoreError(err) {
  if (!err || err instanceof DomainError) return false;
  const code = err.code;
  const msg = String(err.message || "").toLowerCase();
  return (
    code === 10 || // ABORTED
    code === 4 || // DEADLINE_EXCEEDED
    code === 14 || // UNAVAILABLE
    code === "aborted" ||
    code === "unavailable" ||
    code === "deadline-exceeded" ||
    msg.includes("aborted") ||
    msg.includes("contention") ||
    msg.includes("too much contention") ||
    msg.includes("cross-transaction")
  );
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

async function runContendedTransaction(db, fn) {
  let retries = 0;
  while (true) {
    try {
      const result = await db.runTransaction(fn, { maxAttempts: 3 });
      return { result, retries };
    } catch (err) {
      if (isRetryableFirestoreError(err) && retries < MAX_TX_RETRIES) {
        retries += 1;
        const exp = Math.min(MAX_BACKOFF_MS, BASE_BACKOFF_MS * Math.pow(2, retries));
        const jitter = Math.floor(Math.random() * exp * 0.5);
        await sleep(exp + jitter);
        continue;
      }
      throw err;
    }
  }
}

async function getCachedClinicCurrency(db) {
  const now = Date.now();
  if (_currencyCache.expiresAt > now) {
    return _currencyCache.value;
  }
  try {
    const snap = await db.collection("app_constants").doc("currency").get();
    const code =
      (snap.exists && (snap.data()?.code || snap.data()?.name)) || "ILS";
    _currencyCache = { value: String(code), expiresAt: now + CURRENCY_CACHE_TTL_MS };
    return _currencyCache.value;
  } catch {
    return _currencyCache.value || "ILS";
  }
}

/**
 * Direct non-blocking notification delivery that sets fcmSent: true,
 * eliminating redundant onNotificationCreated Cloud Function invocations.
 */
async function deliverNotificationDirect(db, notifData, docId = null) {
  try {
    const payload = {
      ...notifData,
      fcmSent: true,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    };
    const ref = docId
      ? db.collection("notifications").doc(docId)
      : db.collection("notifications").doc();
    await ref.set({ ...payload, id: ref.id });
    await sendFCMPush(payload, ref.id);
  } catch {
    // Non-blocking: notification delivery must never fail a committed booking
  }
}

/**
 * Zero-Firestore-cost per-instance sliding window rate limiter.
 * Eliminates 1 Firestore transaction (1 read + 1 write) per booking API request.
 */
async function enforceRateLimit(_db, uid, action, limitPerMin) {
  const key = `${uid}__${action}`;
  const nowMs = Date.now();
  // Periodic pruning to prevent unbounded Map growth on long-lived instances
  if (_inMemoryRateLimits.size > 5000) {
    for (const [k, entry] of _inMemoryRateLimits.entries()) {
      if (nowMs - entry.windowStartMs >= RATE_LIMIT_WINDOW_MS) {
        _inMemoryRateLimits.delete(k);
      }
    }
  }
  const existing = _inMemoryRateLimits.get(key);
  if (!existing || nowMs - existing.windowStartMs >= RATE_LIMIT_WINDOW_MS) {
    _inMemoryRateLimits.set(key, { windowStartMs: nowMs, count: 1 });
    return;
  }
  if (existing.count >= limitPerMin) {
    throw new DomainError(
      "RATE_LIMITED",
      "Too many requests. Please wait a moment and try again.",
      429
    );
  }
  existing.count += 1;
}

function getIdempotencyKey(req) {
  const raw =
    req.headers["x-idempotency-key"] ||
    req.body?.idempotencyKey ||
    req.body?.requestId;
  if (!raw || typeof raw !== "string" || raw.trim().length < 8) {
    return null;
  }
  return raw.trim().slice(0, 128);
}

function validateExternalLink(url) {
  if (!url) return "";
  const trimmed = String(url).trim();
  if (!trimmed) return "";
  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol !== "https:") {
      throw new DomainError("INVALID_LINK", "Consultation link must use HTTPS.", 400);
    }
    return parsed.toString();
  } catch (e) {
    if (e instanceof DomainError) throw e;
    throw new DomainError("INVALID_LINK", "Invalid consultation link URL.", 400);
  }
}

function detectMeetingProvider(url) {
  if (!url) return "";
  const host = new URL(url).hostname.toLowerCase();
  if (host === "zoom.us" || host.endsWith(".zoom.us")) return "zoom";
  if (host === "meet.google.com") return "google_meet";
  return "other";
}

function parseSlotTimestamp(dateKey, timeSlot) {
  const match = String(timeSlot || "").match(/(\d{1,2}):(\d{2})\s*(AM|PM)?/i);
  const [y, m, d] = dateKey.split("-").map(Number);
  let hour = 9;
  let minute = 0;
  if (match) {
    hour = parseInt(match[1], 10);
    minute = parseInt(match[2], 10);
    const mer = (match[3] || "").toUpperCase();
    if (mer === "PM" && hour < 12) hour += 12;
    if (mer === "AM" && hour === 12) hour = 0;
  }
  return new Date(Date.UTC(y, m - 1, d, hour, minute, 0));
}

async function resolveAuthoritativeCatalog(tx, db, input, defaultCurrency) {
  const type = String(input.type || "clinical").toLowerCase();
  const branchId = String(input.branchId || "main").trim();

  if (type === "clinical" || type === "online") {
    const doctorId = String(input.doctorId || "").trim();
    if (!doctorId) {
      throw new DomainError("INVALID_DOCTOR", "doctorId is required.", 400);
    }
    const docSnap = await tx.get(db.collection("Doctors").doc(doctorId));
    if (!docSnap.exists) {
      throw new DomainError("DOCTOR_NOT_FOUND", "Doctor not found.", 404);
    }
    const docData = docSnap.data() || {};
    if (docData.isAvailable === false || docData.isActive === false) {
      throw new DomainError(
        "DOCTOR_UNAVAILABLE",
        "This doctor is currently unavailable.",
        409
      );
    }
    if (
      input.expectedScheduleVersion !== undefined &&
      docData.scheduleVersion !== undefined &&
      Number(input.expectedScheduleVersion) !== Number(docData.scheduleVersion)
    ) {
      throw new DomainError(
        "SCHEDULE_CHANGED",
        "Doctor schedule was updated. Please refresh available slots.",
        409
      );
    }
    const basePrice =
      type === "online"
        ? Number(
          docData.price_for_online ??
          docData.pirce_for_online ??
          docData.onlinePrice ??
          docData.price ??
          0
        )
        : Number(docData.price ?? 0);
    const maxCapacity =
      type === "online"
        ? 1
        : Math.max(1, Number(docData.maxBooking ?? docData.max_booking ?? 20));

    return {
      type,
      branchId,
      resourceId: doctorId,
      basePrice: Number.isFinite(basePrice) && basePrice >= 0 ? basePrice : 0,
      currency: String(docData.currency || defaultCurrency),
      maxCapacity,
      scheduleVersion: Number(docData.scheduleVersion ?? 1),
      doctorSnapshot: {
        id: doctorId,
        auth_uid: docData.auth_uid || "",
        name_en: docData.name_en || docData.name || "",
        name_ar: docData.name_ar || docData.name || "",
        name_he: docData.name_he || docData.name_en || "",
        specialty: docData.specialty || "",
        image: docData.image || "",
      },
    };
  }

  if (type === "imaging" || type === "radiology" || type === "ultrasound") {
    const categoryId = String(input.categoryId || input.serviceId || "").trim();
    if (!categoryId) {
      throw new DomainError("INVALID_SERVICE", "categoryId is required.", 400);
    }
    const radSnap = await tx.get(db.collection("radiology").doc(categoryId));
    const radData = radSnap.exists ? radSnap.data() || {} : {};
    const basePrice = Number(radData.price ?? input.catalogFallbackPrice ?? 0);
    const maxCapacity = Math.max(
      1,
      Number(radData.max_booking ?? radData.maxBooking ?? 1)
    );
    return {
      type: type === "radiology" ? "imaging" : type,
      branchId,
      resourceId: categoryId,
      basePrice: Number.isFinite(basePrice) && basePrice >= 0 ? basePrice : 0,
      currency: String(radData.currency || defaultCurrency),
      maxCapacity,
      scheduleVersion: Number(radData.scheduleVersion ?? 1),
      imagingSnapshot: {
        categoryId,
        subcategoryId: String(input.subcategoryId || ""),
        name_en: radData.name_en || input.nameEn || "Radiology",
        name_ar: radData.name_ar || input.nameAr || "أشعة",
        name_he: radData.name_he || input.nameHe || radData.name_en || "רדיולוגיה",
      },
    };
  }

  if (type === "cosmetic") {
    const cosmeticId = String(input.cosmeticId || input.categoryId || "").trim();
    if (!cosmeticId) {
      throw new DomainError("INVALID_SERVICE", "cosmeticId is required.", 400);
    }
    const cosSnap = await tx.get(db.collection("cosmetic").doc(cosmeticId));
    const cosData = cosSnap.exists ? cosSnap.data() || {} : {};
    const basePrice = Number(cosData.price ?? input.catalogFallbackPrice ?? 0);
    const maxCapacity = Math.max(
      1,
      Number(cosData.max_booking ?? cosData.maxBooking ?? 1)
    );
    const nameEn = cosData.name_en || input.nameEn || "Cosmetic Service";
    const nameAr = cosData.name_ar || input.nameAr || "علاج تجميلي";
    const nameHe = cosData.name_he || input.nameHe || nameEn;
    return {
      type: "cosmetic",
      branchId,
      resourceId: cosmeticId,
      basePrice: Number.isFinite(basePrice) && basePrice >= 0 ? basePrice : 0,
      currency: String(cosData.currency || defaultCurrency),
      maxCapacity,
      scheduleVersion: Number(cosData.scheduleVersion ?? 1),
      cosmeticSnapshot: {
        cosmeticId,
        categoryId: cosmeticId,
        serviceName: nameEn,
        name_en: nameEn,
        name_ar: nameAr,
        name_he: nameHe,
      },
    };
  }

  if (type === "direct") {
    const serviceId = String(input.serviceId || input.categoryId || "").trim();
    if (!serviceId) {
      throw new DomainError("INVALID_SERVICE", "serviceId is required.", 400);
    }
    const svcSnap = await tx.get(db.collection("service_day").doc(serviceId));
    const svcData = svcSnap.exists ? svcSnap.data() || {} : {};
    const basePrice = Number(svcData.price ?? input.catalogFallbackPrice ?? 0);
    const maxCapacity = Math.max(
      1,
      Number(svcData.max_booking ?? svcData.maxBooking ?? 1)
    );
    return {
      type: "direct",
      branchId,
      resourceId: serviceId,
      basePrice: Number.isFinite(basePrice) && basePrice >= 0 ? basePrice : 0,
      currency: String(svcData.currency || defaultCurrency),
      maxCapacity,
      scheduleVersion: Number(svcData.scheduleVersion ?? 1),
      directSnapshot: {
        serviceId,
        name_en: svcData.name_en || input.nameEn || "Direct Service",
        name_ar: svcData.name_ar || input.nameAr || "خدمة مباشرة",
        name_he: svcData.name_he || input.nameHe || svcData.name_en || "שירות ישיר",
      },
    };
  }

  throw new DomainError("INVALID_TYPE", `Unsupported booking type: ${type}`, 400);
}

/**
 * Atomic, idempotent, slot-scoped booking creation with server-side catalog pricing
 * and atomic coupon / welcome-discount redemption.
 */
exports.createBookingAtomic = onRequest(
  {
    region: REGION,
    memory: "256MiB",
    maxInstances: 40,
    concurrency: 80,
    timeoutSeconds: 30,
  },
  async (req, res) => {
    setCors(req, res);
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

    const startedAt = Date.now();
    const db = admin.firestore();
    let retries = 0;

    try {
      const decoded = await authenticateUser(req);
      const uid = decoded.uid;
      await enforceRateLimit(db, uid, "create_booking", MAX_BOOKING_REQ_PER_MIN);

      const idempotencyKey = getIdempotencyKey(req);
      if (!idempotencyKey) {
        throw new DomainError(
          "MISSING_IDEMPOTENCY_KEY",
          "An X-Idempotency-Key header or idempotencyKey body field (min 8 chars) is required.",
          400
        );
      }

      const body = req.body || {};
      const dateKey = normalizeDateKey(body.date || body.selectedDate);
      const timeSlot = String(body.timeSlot || body.selectedTime || "").trim();
      const requestStatus =
        body.initialStatus === "pending_price" ? "pending_price" : null;
      const discountCodeId = body.discountCodeId
        ? String(body.discountCodeId).trim()
        : null;
      const useWelcomeDiscount = body.useWelcomeDiscount === true;

      if (discountCodeId && useWelcomeDiscount) {
        throw new DomainError(
          "MULTIPLE_DISCOUNTS",
          "Cannot combine a promo coupon with the welcome discount.",
          400
        );
      }

      const defaultCurrency = await getCachedClinicCurrency(db);
      const idemRef = db
        .collection("booking_idempotency")
        .doc(`${uid}__create__${sanitizeKeySegment(idempotencyKey)}`);

      const { result, retries: txRetries } = await runContendedTransaction(
        db,
        async (tx) => {
          // 1. ALL READS FIRST
          const idemSnap = await tx.get(idemRef);
          if (idemSnap.exists && idemSnap.data()?.status === "completed") {
            return {
              idempotentReplay: true,
              response: idemSnap.data().response,
              notifyPayload: null,
            };
          }

          const catalog = await resolveAuthoritativeCatalog(
            tx,
            db,
            body,
            defaultCurrency
          );
          const slotKey = buildSlotKey({
            type: catalog.type,
            branchId: catalog.branchId,
            resourceId: catalog.resourceId,
            dateKey,
            timeSlot,
          });
          const slotRef = db.collection("slot_capacities").doc(slotKey);
          const slotSnap = await tx.get(slotRef);

          // Optional coupon read
          let couponRef = null;
          let couponSnap = null;
          let couponUserRef = null;
          let couponUserSnap = null;
          if (discountCodeId) {
            couponRef = db.collection("discount_codes").doc(discountCodeId);
            couponSnap = await tx.get(couponRef);
            couponUserRef = db
              .collection("discount_code_redemptions")
              .doc(`${discountCodeId}__${uid}`);
            couponUserSnap = await tx.get(couponUserRef);
          }

          // Optional welcome discount reads
          let welcomeCfgSnap = null;
          let welcomeClaimRef = null;
          let welcomeClaimSnap = null;
          if (useWelcomeDiscount) {
            welcomeCfgSnap = await tx.get(
              db.collection("app_constants").doc("welcome_discount")
            );
            welcomeClaimRef = db.collection("welcome_account_claims").doc(uid);
            welcomeClaimSnap = await tx.get(welcomeClaimRef);
          }

          // 2. VALIDATIONS
          const slotData = slotSnap.exists ? slotSnap.data() || {} : {};
          const currentBooked = Number(slotData.bookedCount ?? 0);
          const effectiveMax = Number(
            slotData.overrideMaxCapacity ?? catalog.maxCapacity
          );

          if (currentBooked >= effectiveMax) {
            throw new DomainError(
              "SLOT_FULL",
              "This appointment slot is fully booked.",
              409,
              { bookedCount: currentBooked, maxCapacity: effectiveMax, slotKey }
            );
          }

          const originalAmount = catalog.basePrice;
          let discountAmount = 0;
          let appliedDiscount = null;
          const now = new Date();

          if (discountCodeId) {
            if (!couponSnap.exists) {
              throw new DomainError("INVALID_DISCOUNT", "Discount code not found.", 400);
            }
            const c = couponSnap.data() || {};
            if (c.status !== "active") {
              throw new DomainError("INVALID_DISCOUNT", "Discount code is inactive.", 400);
            }
            const start = c.start_date?.toDate ? c.start_date.toDate() : null;
            const end = c.end_date?.toDate ? c.end_date.toDate() : null;
            if (start && now < start) {
              throw new DomainError("INVALID_DISCOUNT", "Discount code is not active yet.", 400);
            }
            if (end && now > end) {
              throw new DomainError("INVALID_DISCOUNT", "Discount code has expired.", 400);
            }
            if (c.doctor_id && catalog.type !== "clinical" && catalog.type !== "online") {
              throw new DomainError(
                "INVALID_DISCOUNT",
                "Discount code is restricted to a specific doctor.",
                400
              );
            }
            if (c.doctor_id && c.doctor_id !== catalog.resourceId) {
              throw new DomainError(
                "INVALID_DISCOUNT",
                "Discount code is not valid for this doctor.",
                400
              );
            }
            const minPrice = Number(c.minimum_booking_price ?? 0);
            if (minPrice > 0 && originalAmount < minPrice) {
              throw new DomainError(
                "MIN_PRICE_NOT_MET",
                `Minimum booking price of ${minPrice} is required for this code.`,
                400
              );
            }
            const usageLimit = Number(c.usage_limit ?? 0);
            const usedCount = Number(c.used_count ?? 0);
            if (usageLimit > 0 && usedCount >= usageLimit) {
              throw new DomainError(
                "DISCOUNT_EXHAUSTED",
                "Discount code usage limit reached.",
                409
              );
            }
            if (c.is_single_use === true && couponUserSnap?.exists) {
              throw new DomainError(
                "DISCOUNT_ALREADY_USED",
                "You have already used this single-use discount code.",
                409
              );
            }
            if (c.discount_type === "percentage") {
              discountAmount = Math.min(
                originalAmount,
                Math.round((originalAmount * Number(c.value || 0)) / 100)
              );
            } else {
              discountAmount = Math.min(originalAmount, Number(c.value || 0));
            }
            appliedDiscount = {
              code_id: discountCodeId,
              code: c.code || discountCodeId,
              type: c.discount_type || "fixed",
              value: Number(c.value || 0),
              amount: discountAmount,
              source: "coupon",
            };
          } else if (useWelcomeDiscount) {
            const cfg = welcomeCfgSnap?.exists ? welcomeCfgSnap.data() || {} : {};
            if (!cfg.enabled) {
              throw new DomainError(
                "WELCOME_DISCOUNT_DISABLED",
                "Welcome discount campaign is not active.",
                400
              );
            }
            const applicable = Array.isArray(cfg.applicable_services)
              ? cfg.applicable_services
              : [];
            if (applicable.length > 0 && !applicable.includes(catalog.type)) {
              throw new DomainError(
                "WELCOME_DISCOUNT_NOT_APPLICABLE",
                "Welcome discount does not apply to this service.",
                400
              );
            }
            const minPrice = Number(cfg.minimum_booking_price ?? 0);
            if (minPrice > 0 && originalAmount < minPrice) {
              throw new DomainError(
                "MIN_PRICE_NOT_MET",
                `Minimum booking price of ${minPrice} is required.`,
                400
              );
            }
            if (!welcomeClaimSnap?.exists) {
              throw new DomainError(
                "WELCOME_DISCOUNT_NOT_ELIGIBLE",
                "No active welcome discount claim found for this account.",
                403
              );
            }
            const claim = welcomeClaimSnap.data() || {};
            const remaining = Number(claim.remaining_balance ?? 0);
            if (claim.status !== "active" || remaining <= 0) {
              throw new DomainError(
                "WELCOME_DISCOUNT_EXHAUSTED",
                "Your welcome discount has already been used.",
                409
              );
            }
            discountAmount = Math.min(originalAmount, remaining);
            appliedDiscount = {
              code_id: "welcome_discount",
              code: "WELCOME",
              type: cfg.discount_type || "fixed",
              value: discountAmount,
              amount: discountAmount,
              source: "welcome_discount",
            };
          }

          const finalAmount = Math.max(0, originalAmount - discountAmount);
          const bookingId = generateBookingId(catalog.type);
          const bookingRef = db.collection("bookings").doc(bookingId);
          const initialStatus =
            requestStatus ||
            (catalog.type === "online" ? "pending" : "upcoming");
          const slotTimestamp = parseSlotTimestamp(dateKey, timeSlot);
          const nowTs = admin.firestore.Timestamp.now();

          const userInfo = {
            userId: uid,
            name: String(body.userName || decoded.name || "Patient").trim(),
            phone: {
              countryCode: String(body.countryCode || ""),
              number: String(body.phoneNumber || ""),
              full_phone: `${body.countryCode || ""}${body.phoneNumber || ""}`.trim(),
            },
          };

          const bookingDoc = {
            id: bookingId,
            type: catalog.type,
            branchId: catalog.branchId,
            slotKey,
            scheduleVersion: catalog.scheduleVersion,
            reservationReleased: false,
            skipTriggerNotification: true,
            idempotencyKey,
            user: userInfo,
            userId: uid,
            ...(catalog.doctorSnapshot ? { doctor: catalog.doctorSnapshot } : {}),
            ...(catalog.imagingSnapshot ? { imaging: catalog.imagingSnapshot } : {}),
            ...(catalog.cosmeticSnapshot ? { cosmetic: catalog.cosmeticSnapshot } : {}),
            ...(catalog.directSnapshot ? { direct: catalog.directSnapshot } : {}),
            schedule: {
              date: dateKey,
              time: timeSlot,
              timestamp: admin.firestore.Timestamp.fromDate(slotTimestamp),
            },
            status: {
              current: initialStatus,
              label: initialStatus,
              history: [
                {
                  status: initialStatus,
                  changed_at: nowTs,
                  changed_by: "user",
                  note: "Booking created",
                },
              ],
            },
            payment: {
              status: "pending",
              method: "cash",
              currency: catalog.currency,
              original_amount: originalAmount,
              amount: finalAmount,
              discount_amount: discountAmount,
              ...(appliedDiscount ? { discount: appliedDiscount } : {}),
            },
            pricing: {
              original: originalAmount,
              discount: discountAmount,
              total: finalAmount,
              currency: catalog.currency,
            },
            meetingLink: validateExternalLink(body.meetingLink || ""),
            reminders: {
              "12h_before": { sent: false },
              "24h_before": { sent: false },
              "30m_before": { sent: false },
            },
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          };

          // 3. ALL WRITES
          tx.set(bookingRef, bookingDoc);

          tx.set(
            slotRef,
            {
              slotKey,
              type: catalog.type,
              branchId: catalog.branchId,
              resourceId: catalog.resourceId,
              dateKey,
              timeSlot,
              bookedCount: currentBooked + 1,
              maxCapacity: effectiveMax,
              updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            },
            { merge: true }
          );

          // Backward-compatible mirror for legacy clinical doctor_booking_stats readers
          if (catalog.type === "clinical") {
            const legacyStatRef = db
              .collection("doctor_booking_stats")
              .doc(`${catalog.resourceId}_${dateKey}`);
            tx.set(
              legacyStatRef,
              {
                doctorId: catalog.resourceId,
                date: dateKey,
                count: currentBooked + 1,
                maxBooking: effectiveMax,
                updatedAt: admin.firestore.FieldValue.serverTimestamp(),
              },
              { merge: true }
            );
          }

          if (discountCodeId && couponRef && couponSnap?.exists) {
            const c = couponSnap.data() || {};
            const nextUsed = Number(c.used_count ?? 0) + 1;
            const limit = Number(c.usage_limit ?? 0);
            tx.update(couponRef, {
              used_count: nextUsed,
              ...(limit > 0 && nextUsed >= limit ? { status: "expired" } : {}),
              updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            });
            if (couponUserRef) {
              tx.set(couponUserRef, {
                codeId: discountCodeId,
                uid,
                bookingId,
                usedAt: admin.firestore.FieldValue.serverTimestamp(),
              });
            }
          }

          if (useWelcomeDiscount && welcomeClaimRef && welcomeClaimSnap?.exists) {
            const cfg = welcomeCfgSnap?.data() || {};
            const claim = welcomeClaimSnap.data() || {};
            const remaining = Number(claim.remaining_balance ?? 0);
            const oneTime = cfg.usage_mode === "one_time";
            const nextBalance = oneTime ? 0 : Math.max(0, remaining - discountAmount);
            tx.update(welcomeClaimRef, {
              remaining_balance: nextBalance,
              used_amount: Number(claim.used_amount ?? 0) + discountAmount,
              redemption_count: Number(claim.redemption_count ?? 0) + 1,
              status: nextBalance <= 0 ? "exhausted" : "active",
              last_booking_id: bookingId,
              updated_at: admin.firestore.FieldValue.serverTimestamp(),
            });
            tx.set(db.collection("welcome_discount_redemptions").doc(bookingId), {
              booking_id: bookingId,
              uid,
              service_type: catalog.type,
              original_price: originalAmount,
              discount_amount: discountAmount,
              final_price: finalAmount,
              status: "redeemed",
              created_at: admin.firestore.FieldValue.serverTimestamp(),
            });
          }

          const responsePayload = {
            success: true,
            bookingId,
            slotKey,
            status: initialStatus,
            bookedCount: currentBooked + 1,
            maxCapacity: effectiveMax,
            pricing: bookingDoc.pricing,
          };

          tx.set(idemRef, {
            uid,
            action: "create",
            status: "completed",
            bookingId,
            response: responsePayload,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
          });

          return {
            idempotentReplay: false,
            response: responsePayload,
            notifyPayload: {
              bookingId,
              uid,
              type: catalog.type,
              dateKey,
              timeSlot,
              doctorAuthUid: catalog.doctorSnapshot?.auth_uid || null,
            },
          };
        }
      );

      retries = txRetries;

      // Non-blocking direct notifications (fcmSent: true eliminates redundant onNotificationCreated trigger chains)
      if (!result.idempotentReplay && result.notifyPayload) {
        const np = result.notifyPayload;
        Promise.allSettled([
          db.collection("admin_notifications").doc(`bkg_${np.bookingId}`).set({
            bookingId: np.bookingId,
            type: "new_booking",
            bookingType: np.type,
            date: np.dateKey,
            time: np.timeSlot,
            read: false,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
          }),
          deliverNotificationDirect(
            db,
            {
              userId: np.uid,
              type: "booking",
              title: {
                en: "Booking Received",
                ar: "تم استلام الحجز",
                he: "ההזמנה התקבלה",
              },
              body: {
                en: `Your appointment ${np.bookingId} for ${np.dateKey} ${np.timeSlot} has been recorded.`,
                ar: `تم تسجيل موعدك رقم ${np.bookingId} ليوم ${np.dateKey} الساعة ${np.timeSlot}.`,
                he: `התור שלך ${np.bookingId} לתאריך ${np.dateKey} בשעה ${np.timeSlot} נרשם.`,
              },
              data: { bookingId: np.bookingId, screen: "booking_details" },
              priority: "high",
              status: { read: false, readAt: null, delivered: true },
            },
            `pat_bkg_${np.bookingId}`
          ),
          np.doctorAuthUid
            ? deliverNotificationDirect(
              db,
              {
                userId: np.doctorAuthUid,
                type: "booking",
                title: {
                  en: "New Appointment Request",
                  ar: "طلب حجز موعد جديد",
                  he: "בקשת תור חדשה",
                },
                body: {
                  en: `A new ${np.type} appointment was booked for ${np.dateKey} ${np.timeSlot}.`,
                  ar: `تم حجز موعد جديد ليوم ${np.dateKey} الساعة ${np.timeSlot}.`,
                  he: `נקבע תור חדש לתאריך ${np.dateKey} בשעה ${np.timeSlot}.`,
                },
                data: { bookingId: np.bookingId, screen: "doctor_booking_details" },
                priority: "high",
                status: { read: false, readAt: null, delivered: true },
              },
              `doc_bkg_${np.bookingId}`
            )
            : Promise.resolve(),
        ]).catch(() => { });
      }

      logMetric({
        operation: "createBookingAtomic",
        outcome: "success",
        idempotentReplay: result.idempotentReplay,
        retries,
        latencyMs: Date.now() - startedAt,
        slotKey: result.response?.slotKey,
      });

      return res.status(200).json({
        ...result.response,
        idempotentReplay: result.idempotentReplay,
      });
    } catch (err) {
      const status = err instanceof DomainError ? err.httpStatus : 500;
      const code = err instanceof DomainError ? err.code : "INTERNAL_ERROR";
      logMetric({
        operation: "createBookingAtomic",
        outcome: "error",
        errorCode: code,
        retries,
        latencyMs: Date.now() - startedAt,
      });
      return res.status(status).json({
        success: false,
        code,
        message:
          err instanceof DomainError
            ? err.message
            : "Unable to complete booking right now. Please retry.",
        ...(err instanceof DomainError && err.details ? { details: err.details } : {}),
      });
    }
  }
);

/**
 * Atomic, idempotent booking cancellation.
 * Releases slot capacity exactly once and enforces status & policy rules.
 */
exports.cancelBookingAtomic = onRequest(
  {
    region: REGION,
    maxInstances: 30,
    concurrency: 80,
    timeoutSeconds: 20,
  },
  async (req, res) => {
    setCors(req, res);
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

    const startedAt = Date.now();
    const db = admin.firestore();
    let retries = 0;

    try {
      const decoded = await authenticateUser(req);
      const uid = decoded.uid;
      await enforceRateLimit(db, uid, "cancel_booking", MAX_GENERAL_REQ_PER_MIN);

      const bookingId = String(req.body?.bookingId || "").trim();
      const reason = String(req.body?.reason || "").trim().slice(0, 500);
      if (!bookingId) {
        throw new DomainError("INVALID_BOOKING_ID", "bookingId is required.", 400);
      }

      const isAdmin = await hasAdminPermission(db, decoded, "bookings.edit");
      const bookingRef = db.collection("bookings").doc(bookingId);

      const { result, retries: txRetries } = await runContendedTransaction(
        db,
        async (tx) => {
          const snap = await tx.get(bookingRef);
          if (!snap.exists) {
            throw new DomainError("BOOKING_NOT_FOUND", "Booking not found.", 404);
          }
          const data = snap.data() || {};
          const ownerUid = data.user?.userId || data.userId;
          const doctorUid = data.doctor?.auth_uid;
          const isOwner = ownerUid === uid;
          const isDoctor = doctorUid && doctorUid === uid;

          if (!isOwner && !isDoctor && !isAdmin) {
            throw new DomainError("FORBIDDEN", "Not authorized to cancel this booking.", 403);
          }

          const currentStatus = String(
            data.status?.current || data.status || ""
          ).toLowerCase();

          // Idempotent success if already cancelled
          if (currentStatus === "cancelled") {
            return {
              alreadyCancelled: true,
              response: {
                success: true,
                bookingId,
                status: "cancelled",
                idempotentReplay: true,
              },
            };
          }

          if (
            currentStatus === "completed" ||
            currentStatus === "no_show" ||
            currentStatus === "rejected"
          ) {
            throw new DomainError(
              "INVALID_TRANSITION",
              `Cannot cancel a booking with status '${currentStatus}'.`,
              409
            );
          }
          if (currentStatus === "in_progress" && !isAdmin) {
            throw new DomainError(
              "INVALID_TRANSITION",
              "In-progress appointments cannot be cancelled directly.",
              409
            );
          }

          const slotKey =
            data.slotKey ||
            (data.type && data.schedule?.date
              ? buildSlotKey({
                type: data.type,
                branchId: data.branchId || "main",
                resourceId:
                  data.doctor?.id ||
                  data.imaging?.categoryId ||
                  data.cosmetic?.cosmeticId ||
                  data.direct?.serviceId ||
                  "unknown",
                dateKey: normalizeDateKey(data.schedule.date),
                timeSlot: data.schedule.time || "",
              })
              : null);

          let slotRef = null;
          let slotSnap = null;
          if (slotKey && data.reservationReleased !== true) {
            slotRef = db.collection("slot_capacities").doc(slotKey);
            slotSnap = await tx.get(slotRef);
          }

          let legacyStatRef = null;
          let legacyStatSnap = null;
          if (
            data.type === "clinical" &&
            data.doctor?.id &&
            data.schedule?.date &&
            data.reservationReleased !== true
          ) {
            legacyStatRef = db
              .collection("doctor_booking_stats")
              .doc(`${data.doctor.id}_${normalizeDateKey(data.schedule.date)}`);
            legacyStatSnap = await tx.get(legacyStatRef);
          }

          const welcomeRefundCtx = await prepareWelcomeDiscountRefund(
            tx,
            db,
            bookingId,
            data
          );

          const nowTs = admin.firestore.Timestamp.now();
          const changedBy = isAdmin ? "admin" : isDoctor ? "doctor" : "user";

          tx.update(bookingRef, {
            "status.current": "cancelled",
            "status.label": "cancelled",
            "status.history": admin.firestore.FieldValue.arrayUnion({
              status: "cancelled",
              changed_at: nowTs,
              changed_by: changedBy,
              note: reason || "Cancelled",
            }),
            reservationReleased: true,
            cancellationReason: reason || null,
            cancelledAt: admin.firestore.FieldValue.serverTimestamp(),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          });

          if (slotRef && slotSnap?.exists) {
            const cur = Number(slotSnap.data()?.bookedCount ?? 0);
            tx.update(slotRef, {
              bookedCount: Math.max(0, cur - 1),
              updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            });
          }

          if (legacyStatRef && legacyStatSnap?.exists) {
            const cur = Number(legacyStatSnap.data()?.count ?? 0);
            tx.update(legacyStatRef, {
              count: Math.max(0, cur - 1),
              updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            });
          }

          applyWelcomeDiscountRefund(tx, welcomeRefundCtx);

          return {
            alreadyCancelled: false,
            response: {
              success: true,
              bookingId,
              status: "cancelled",
              idempotentReplay: false,
            },
          };
        }
      );

      retries = txRetries;
      logMetric({
        operation: "cancelBookingAtomic",
        outcome: "success",
        idempotentReplay: result.alreadyCancelled,
        retries,
        latencyMs: Date.now() - startedAt,
      });

      return res.status(200).json(result.response);
    } catch (err) {
      const status = err instanceof DomainError ? err.httpStatus : 500;
      const code = err instanceof DomainError ? err.code : "INTERNAL_ERROR";
      logMetric({
        operation: "cancelBookingAtomic",
        outcome: "error",
        errorCode: code,
        retries,
        latencyMs: Date.now() - startedAt,
      });
      return res.status(status).json({
        success: false,
        code,
        message: err instanceof DomainError ? err.message : "Failed to cancel booking.",
      });
    }
  }
);

/**
 * Atomic, idempotent self-service appointment rescheduling.
 * Guarantees that if the destination slot is full, the original reservation remains intact.
 */
exports.rescheduleBookingAtomic = onRequest(
  {
    region: REGION,
    maxInstances: 30,
    concurrency: 80,
    timeoutSeconds: 25,
  },
  async (req, res) => {
    setCors(req, res);
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

    const startedAt = Date.now();
    const db = admin.firestore();
    let retries = 0;

    try {
      const decoded = await authenticateUser(req);
      const uid = decoded.uid;
      await enforceRateLimit(db, uid, "reschedule_booking", MAX_GENERAL_REQ_PER_MIN);

      const bookingId = String(req.body?.bookingId || "").trim();
      const newDateKey = normalizeDateKey(req.body?.newDate);
      const newTimeSlot = String(req.body?.newTime || "").trim();
      const idempotencyKey =
        getIdempotencyKey(req) || `resched_${bookingId}_${newDateKey}_${newTimeSlot}`;

      if (!bookingId || !newTimeSlot) {
        throw new DomainError(
          "INVALID_INPUT",
          "bookingId, newDate, and newTime are required.",
          400
        );
      }

      const isAdmin = await hasAdminPermission(db, decoded, "bookings.edit");
      const bookingRef = db.collection("bookings").doc(bookingId);
      const idemRef = db
        .collection("booking_idempotency")
        .doc(`${uid}__resched__${sanitizeKeySegment(idempotencyKey)}`);

      const { result, retries: txRetries } = await runContendedTransaction(
        db,
        async (tx) => {
          const idemSnap = await tx.get(idemRef);
          if (idemSnap.exists && idemSnap.data()?.status === "completed") {
            return {
              idempotentReplay: true,
              response: idemSnap.data().response,
              notify: null,
            };
          }

          const bookingSnap = await tx.get(bookingRef);
          if (!bookingSnap.exists) {
            throw new DomainError("BOOKING_NOT_FOUND", "Booking not found.", 404);
          }
          const data = bookingSnap.data() || {};
          const ownerUid = data.user?.userId || data.userId;
          if (ownerUid !== uid && !isAdmin) {
            throw new DomainError(
              "FORBIDDEN",
              "Not authorized to reschedule this booking.",
              403
            );
          }

          const currentStatus = String(
            data.status?.current || data.status || ""
          ).toLowerCase();
          if (!["upcoming", "confirmed", "pending"].includes(currentStatus)) {
            throw new DomainError(
              "INVALID_TRANSITION",
              `Bookings with status '${currentStatus}' cannot be rescheduled.`,
              409
            );
          }

          const oldDateKey = data.schedule?.date
            ? normalizeDateKey(data.schedule.date)
            : "";
          const oldTimeSlot = String(data.schedule?.time || "").trim();
          if (oldDateKey === newDateKey && oldTimeSlot === newTimeSlot) {
            throw new DomainError(
              "SAME_SLOT",
              "Please choose a different date or time slot.",
              400
            );
          }

          const type = String(data.type || "clinical").toLowerCase();
          const branchId = String(data.branchId || "main");
          const resourceId =
            data.doctor?.id ||
            data.imaging?.categoryId ||
            data.cosmetic?.cosmeticId ||
            data.direct?.serviceId ||
            "unknown";

          const oldSlotKey =
            data.slotKey ||
            buildSlotKey({
              type,
              branchId,
              resourceId,
              dateKey: oldDateKey,
              timeSlot: oldTimeSlot,
            });
          const newSlotKey = buildSlotKey({
            type,
            branchId,
            resourceId,
            dateKey: newDateKey,
            timeSlot: newTimeSlot,
          });

          // Read destination & source slot docs + authoritative doctor max capacity
          const newSlotRef = db.collection("slot_capacities").doc(newSlotKey);
          const oldSlotRef =
            oldSlotKey !== newSlotKey
              ? db.collection("slot_capacities").doc(oldSlotKey)
              : null;

          const newSlotSnap = await tx.get(newSlotRef);
          const oldSlotSnap = oldSlotRef ? await tx.get(oldSlotRef) : null;

          let defaultMax = type === "online" ? 1 : 20;
          if ((type === "clinical" || type === "online") && data.doctor?.id) {
            const docSnap = await tx.get(db.collection("Doctors").doc(data.doctor.id));
            if (docSnap.exists) {
              const dd = docSnap.data() || {};
              defaultMax =
                type === "online"
                  ? 1
                  : Math.max(1, Number(dd.maxBooking ?? dd.max_booking ?? 20));
            }
          } else {
            defaultMax = 1;
          }

          if (oldSlotKey !== newSlotKey) {
            const newBooked = Number(newSlotSnap.data()?.bookedCount ?? 0);
            const newMax = Number(
              newSlotSnap.data()?.overrideMaxCapacity ??
              newSlotSnap.data()?.maxCapacity ??
              defaultMax
            );
            if (newBooked >= newMax) {
              throw new DomainError(
                "SLOT_FULL",
                "The requested new time slot is fully booked.",
                409
              );
            }

            tx.set(
              newSlotRef,
              {
                slotKey: newSlotKey,
                type,
                branchId,
                resourceId,
                dateKey: newDateKey,
                timeSlot: newTimeSlot,
                bookedCount: newBooked + 1,
                maxCapacity: newMax,
                updatedAt: admin.firestore.FieldValue.serverTimestamp(),
              },
              { merge: true }
            );

            if (oldSlotRef && oldSlotSnap?.exists && data.reservationReleased !== true) {
              const oldBooked = Number(oldSlotSnap.data()?.bookedCount ?? 0);
              tx.update(oldSlotRef, {
                bookedCount: Math.max(0, oldBooked - 1),
                updatedAt: admin.firestore.FieldValue.serverTimestamp(),
              });
            }
          }

          const nowTs = admin.firestore.Timestamp.now();
          const newTimestamp = parseSlotTimestamp(newDateKey, newTimeSlot);

          tx.update(bookingRef, {
            slotKey: newSlotKey,
            "schedule.date": newDateKey,
            "schedule.time": newTimeSlot,
            "schedule.timestamp": admin.firestore.Timestamp.fromDate(newTimestamp),
            "reminders.12h_before.sent": false,
            "reminders.24h_before.sent": false,
            "reminders.30m_before.sent": false,
            rescheduleHistory: admin.firestore.FieldValue.arrayUnion({
              fromDate: oldDateKey,
              fromTime: oldTimeSlot,
              toDate: newDateKey,
              toTime: newTimeSlot,
              changedAt: nowTs,
              changedBy: isAdmin ? "admin" : "user",
            }),
            "status.history": admin.firestore.FieldValue.arrayUnion({
              status: currentStatus,
              changed_at: nowTs,
              changed_by: isAdmin ? "admin" : "user",
              note: `Rescheduled from ${oldDateKey} ${oldTimeSlot} to ${newDateKey} ${newTimeSlot}`,
            }),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          });

          const responsePayload = {
            success: true,
            bookingId,
            slotKey: newSlotKey,
            schedule: { date: newDateKey, time: newTimeSlot },
          };

          tx.set(idemRef, {
            uid,
            action: "reschedule",
            status: "completed",
            bookingId,
            response: responsePayload,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
          });

          return {
            idempotentReplay: false,
            response: responsePayload,
            notify: {
              patientUid: ownerUid,
              doctorUid: data.doctor?.auth_uid || null,
              newDateKey,
              newTimeSlot,
            },
          };
        }
      );

      retries = txRetries;

      // Non-blocking direct notifications (fcmSent: true avoids extra onNotificationCreated triggers)
      if (!result.idempotentReplay && result.notify) {
        const n = result.notify;
        const notifTargets = [n.patientUid, n.doctorUid].filter(Boolean);
        Promise.allSettled(
          notifTargets.map((targetUid) =>
            deliverNotificationDirect(db, {
              userId: targetUid,
              type: "booking",
              title: {
                en: "Appointment Rescheduled",
                ar: "تم تعديل موعد الحجز",
                he: "מועד התור עודכן",
              },
              body: {
                en: `Appointment ${bookingId} has been moved to ${n.newDateKey} at ${n.newTimeSlot}.`,
                ar: `تم نقل الموعد ${bookingId} إلى يوم ${n.newDateKey} الساعة ${n.newTimeSlot}.`,
                he: `התור ${bookingId} הועבר לתאריך ${n.newDateKey} בשעה ${n.newTimeSlot}.`,
              },
              data: { bookingId, screen: "booking_details" },
              priority: "high",
              status: { read: false, readAt: null, delivered: true },
            })
          )
        ).catch(() => { });
      }

      logMetric({
        operation: "rescheduleBookingAtomic",
        outcome: "success",
        idempotentReplay: result.idempotentReplay,
        retries,
        latencyMs: Date.now() - startedAt,
      });

      return res.status(200).json({
        ...result.response,
        idempotentReplay: result.idempotentReplay,
      });
    } catch (err) {
      const status = err instanceof DomainError ? err.httpStatus : 500;
      const code = err instanceof DomainError ? err.code : "INTERNAL_ERROR";
      logMetric({
        operation: "rescheduleBookingAtomic",
        outcome: "error",
        errorCode: code,
        retries,
        latencyMs: Date.now() - startedAt,
      });
      return res.status(status).json({
        success: false,
        code,
        message:
          err instanceof DomainError ? err.message : "Failed to reschedule booking.",
      });
    }
  }
);

/**
 * Doctor & Admin canonical booking status transitions
 * (Accept, Reject, Start In-Progress, Complete, Mark No-Show, Update External Meeting Link).
 */
exports.transitionBookingStatus = onRequest(
  {
    region: REGION,
    maxInstances: 30,
    concurrency: 80,
    timeoutSeconds: 20,
  },
  async (req, res) => {
    setCors(req, res);
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

    const startedAt = Date.now();
    const db = admin.firestore();
    let retries = 0;

    try {
      const decoded = await authenticateUser(req);
      const uid = decoded.uid;
      await enforceRateLimit(db, uid, "transition_status", MAX_GENERAL_REQ_PER_MIN);

      const bookingId = String(req.body?.bookingId || "").trim();
      const targetStatus = String(req.body?.status || "").trim().toLowerCase();
      const note = String(req.body?.note || "").trim().slice(0, 500);
      const meetingLink =
        req.body?.meetingLink !== undefined
          ? validateExternalLink(req.body.meetingLink)
          : undefined;

      if (!bookingId || !targetStatus) {
        throw new DomainError("INVALID_INPUT", "bookingId and status are required.", 400);
      }

      const isAdmin = await hasAdminPermission(db, decoded, "bookings.edit");
      const bookingRef = db.collection("bookings").doc(bookingId);

      const { result, retries: txRetries } = await runContendedTransaction(
        db,
        async (tx) => {
          const snap = await tx.get(bookingRef);
          if (!snap.exists) {
            throw new DomainError("BOOKING_NOT_FOUND", "Booking not found.", 404);
          }
          const data = snap.data() || {};
          const isDoctor = data.doctor?.auth_uid && data.doctor.auth_uid === uid;
          if (!isDoctor && !isAdmin) {
            throw new DomainError(
              "FORBIDDEN",
              "Only the assigned doctor or an admin can update this appointment status.",
              403
            );
          }

          const currentStatus = String(
            data.status?.current || data.status || "pending"
          ).toLowerCase();

          if (currentStatus === targetStatus && meetingLink === undefined) {
            return {
              idempotentReplay: true,
              patientUid: data.user?.userId || data.userId || null,
              response: {
                success: true,
                bookingId,
                status: targetStatus,
                idempotentReplay: true,
              },
            };
          }

          if (currentStatus === targetStatus && meetingLink !== undefined) {
            const meetingUpdates = {
              meetingLink,
              meetingProvider: detectMeetingProvider(meetingLink),
              meetingStatus: meetingLink ? "ready" : "pending",
              meetingUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
              meetingUpdatedBy: decoded.uid,
              updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            };
            tx.update(bookingRef, meetingUpdates);
            return {
              idempotentReplay: false,
              meetingLinkUpdatedOnly: Boolean(meetingLink),
              patientUid: data.user?.userId || data.userId || null,
              response: {
                success: true,
                bookingId,
                status: targetStatus,
                meetingLink,
                idempotentReplay: false,
              },
            };
          }

          const allowed = CANONICAL_TRANSITIONS[currentStatus];
          if (!allowed || !allowed.has(targetStatus)) {
            throw new DomainError(
              "INVALID_TRANSITION",
              `Transition from '${currentStatus}' to '${targetStatus}' is not allowed.`,
              409
            );
          }

          const shouldReleaseSlot =
            (targetStatus === "rejected" || targetStatus === "cancelled") &&
            ACTIVE_RESERVED_STATUSES.has(currentStatus) &&
            data.reservationReleased !== true;

          let slotRef = null;
          let slotSnap = null;
          if (shouldReleaseSlot && data.slotKey) {
            slotRef = db.collection("slot_capacities").doc(data.slotKey);
            slotSnap = await tx.get(slotRef);
          }

          const welcomeRefundCtx =
            targetStatus === "cancelled" || targetStatus === "rejected"
              ? await prepareWelcomeDiscountRefund(tx, db, bookingId, data)
              : null;

          const nowTs = admin.firestore.Timestamp.now();
          const updates = {
            "status.current": targetStatus,
            "status.label": targetStatus,
            "status.history": admin.firestore.FieldValue.arrayUnion({
              status: targetStatus,
              changed_at: nowTs,
              changed_by: isAdmin ? "admin" : "doctor",
              note: note || `Status changed to ${targetStatus}`,
            }),
            updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          };
          if (shouldReleaseSlot) updates.reservationReleased = true;
          if (meetingLink !== undefined) {
            updates.meetingLink = meetingLink;
            updates.meetingProvider = detectMeetingProvider(meetingLink);
            updates.meetingStatus = meetingLink ? "ready" : "pending";
            updates.meetingUpdatedAt = admin.firestore.FieldValue.serverTimestamp();
            updates.meetingUpdatedBy = decoded.uid;
          }
          if (targetStatus === "completed") {
            updates["timeline.completedAt"] =
              admin.firestore.FieldValue.serverTimestamp();
          }

          tx.update(bookingRef, updates);

          if (slotRef && slotSnap?.exists) {
            const cur = Number(slotSnap.data()?.bookedCount ?? 0);
            tx.update(slotRef, {
              bookedCount: Math.max(0, cur - 1),
              updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            });
          }

          applyWelcomeDiscountRefund(tx, welcomeRefundCtx);

          return {
            idempotentReplay: false,
            patientUid: data.user?.userId || data.userId || null,
            response: {
              success: true,
              bookingId,
              status: targetStatus,
              idempotentReplay: false,
            },
          };
        }
      );

      retries = txRetries;

      if (!result.idempotentReplay && result.patientUid) {
        if (result.meetingLinkUpdatedOnly) {
          deliverNotificationDirect(db, {
            userId: result.patientUid,
            type: "booking",
            title: {
              en: "Online Consultation Link Ready 🎥",
              ar: "رابط الاستشارة الأونلاين جاهز 🎥",
              he: "הקישור לייעוץ המקוון מוכן 🎥",
            },
            body: {
              en: `Your meeting link for appointment ${bookingId} is now available.`,
              ar: `تم إضافة رابط الاجتماع لموعدك ${bookingId}. يمكنك الانضمام في الوقت المحدد.`,
              he: `הקישור לפגישה עבור תור ${bookingId} זמין כעת.`,
            },
            data: { bookingId, screen: "booking_details" },
            priority: "high",
            status: { read: false, readAt: null, delivered: true },
          }).catch(() => { });
        } else {
          const labels = {
            upcoming: { en: "Confirmed", ar: "مؤكد", he: "אושר" },
            confirmed: { en: "Confirmed", ar: "مؤكد", he: "אושר" },
            in_progress: { en: "In Progress", ar: "جارٍ الآن", he: "בתהליך" },
            completed: { en: "Completed", ar: "مكتمل", he: "הושלם" },
            no_show: { en: "Marked as No-Show", ar: "لم يحضر", he: "לא הגיע" },
            rejected: { en: "Declined", ar: "مرفوض", he: "נדחה" },
            cancelled: { en: "Cancelled", ar: "ملغي", he: "בוטל" },
          };
          const lbl = labels[targetStatus] || { en: targetStatus, ar: targetStatus, he: targetStatus };
          deliverNotificationDirect(db, {
            userId: result.patientUid,
            type: "booking",
            title: {
              en: `Appointment ${lbl.en}`,
              ar: `حالة الموعد: ${lbl.ar}`,
              he: `סטטוס התור: ${lbl.he}`,
            },
            body: {
              en: `Your appointment ${bookingId} status is now ${lbl.en}.`,
              ar: `أصبحت حالة موعدك ${bookingId} الآن: ${lbl.ar}.`,
              he: `סטטוס התור שלך ${bookingId} עודכן ל-${lbl.he}.`,
            },
            data: { bookingId, screen: "booking_details" },
            priority: "high",
            status: { read: false, readAt: null, delivered: true },
          }).catch(() => { });
        }
      }

      logMetric({
        operation: "transitionBookingStatus",
        outcome: "success",
        targetStatus,
        retries,
        latencyMs: Date.now() - startedAt,
      });

      return res.status(200).json(result.response);
    } catch (err) {
      const status = err instanceof DomainError ? err.httpStatus : 500;
      const code = err instanceof DomainError ? err.code : "INTERNAL_ERROR";
      logMetric({
        operation: "transitionBookingStatus",
        outcome: "error",
        errorCode: code,
        retries,
        latencyMs: Date.now() - startedAt,
      });
      return res.status(status).json({
        success: false,
        code,
        message: err instanceof DomainError ? err.message : "Failed to update status.",
      });
    }
  }
);

/**
 * Atomic, idempotent confirmation for a priced radiology booking.
 * Fixes the serverTimestamp-in-arrayUnion crash and enforces coupon validation.
 */
exports.confirmRadiologyBookingAtomic = onRequest(
  {
    region: REGION,
    maxInstances: 20,
    concurrency: 60,
    timeoutSeconds: 20,
  },
  async (req, res) => {
    setCors(req, res);
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

    const db = admin.firestore();
    try {
      const decoded = await authenticateUser(req);
      const uid = decoded.uid;
      await enforceRateLimit(db, uid, "confirm_radiology", MAX_GENERAL_REQ_PER_MIN);

      const bookingId = String(req.body?.bookingId || "").trim();
      const discountCodeId = req.body?.discountCodeId
        ? String(req.body.discountCodeId).trim()
        : null;
      if (!bookingId) {
        throw new DomainError("INVALID_INPUT", "bookingId is required.", 400);
      }

      const bookingRef = db.collection("bookings").doc(bookingId);
      const inquiryRef = db.collection("radiology_price_inquiries").doc(bookingId);

      const { result } = await runContendedTransaction(db, async (tx) => {
        const snap = await tx.get(bookingRef);
        if (!snap.exists) {
          throw new DomainError("BOOKING_NOT_FOUND", "Booking not found.", 404);
        }
        const data = snap.data() || {};
        const ownerUid = data.user?.userId || data.userId;
        if (ownerUid !== uid) {
          throw new DomainError("FORBIDDEN", "Not authorized to confirm this booking.", 403);
        }
        const currentStatus = String(data.status?.current || "").toLowerCase();
        if (currentStatus === "confirmed" || currentStatus === "upcoming") {
          return {
            success: true,
            bookingId,
            status: currentStatus,
            idempotentReplay: true,
          };
        }

        // Firestore transactions require all reads before any writes.
        const inquirySnap = await tx.get(inquiryRef);
        const determinedPrice = inquirySnap.exists
          ? Number(inquirySnap.data()?.determinedPrice ?? 0)
          : 0;
        const baseAmount =
          determinedPrice > 0
            ? determinedPrice
            : Number(data.payment?.original_amount ?? data.payment?.amount ?? 0);
        let discountAmount = 0;
        let appliedDiscount = null;

        let couponRef = null;
        let couponSnap = null;
        let couponUserRef = null;
        let couponUserSnap = null;
        if (discountCodeId) {
          couponRef = db.collection("discount_codes").doc(discountCodeId);
          couponSnap = await tx.get(couponRef);
          couponUserRef = db
            .collection("discount_code_redemptions")
            .doc(`${discountCodeId}__${uid}`);
          couponUserSnap = await tx.get(couponUserRef);

          if (!couponSnap.exists || couponSnap.data()?.status !== "active") {
            throw new DomainError("INVALID_DISCOUNT", "Discount code is invalid.", 400);
          }
          const c = couponSnap.data() || {};
          const minPrice = Number(c.minimum_booking_price ?? 0);
          if (minPrice > 0 && baseAmount < minPrice) {
            throw new DomainError("MIN_PRICE_NOT_MET", "Minimum price not met.", 400);
          }
          const limit = Number(c.usage_limit ?? 0);
          const used = Number(c.used_count ?? 0);
          if (limit > 0 && used >= limit) {
            throw new DomainError("DISCOUNT_EXHAUSTED", "Coupon limit reached.", 409);
          }
          if (c.is_single_use === true && couponUserSnap?.exists) {
            throw new DomainError("DISCOUNT_ALREADY_USED", "Coupon already used.", 409);
          }
          discountAmount =
            c.discount_type === "percentage"
              ? Math.min(baseAmount, Math.round((baseAmount * Number(c.value || 0)) / 100))
              : Math.min(baseAmount, Number(c.value || 0));
          appliedDiscount = {
            code_id: discountCodeId,
            code: c.code || discountCodeId,
            amount: discountAmount,
          };
        }

        const finalAmount = Math.max(0, baseAmount - discountAmount);
        const nowTs = admin.firestore.Timestamp.now();

        tx.update(bookingRef, {
          "status.current": "confirmed",
          "status.label": "confirmed",
          "status.history": admin.firestore.FieldValue.arrayUnion({
            status: "confirmed",
            changed_at: nowTs,
            changed_by: "user",
            note: "Confirmed after price inquiry",
          }),
          "payment.amount": finalAmount,
          "payment.original_amount": baseAmount,
          "payment.discount_amount": discountAmount,
          ...(appliedDiscount ? { "payment.discount": appliedDiscount } : {}),
          "pricing.total": finalAmount,
          "pricing.discount": discountAmount,
          "timeline.confirmedAt": admin.firestore.FieldValue.serverTimestamp(),
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        if (inquirySnap.exists) {
          tx.update(inquiryRef, { status: "confirmed" });
        }

        if (couponRef && couponSnap?.exists) {
          const c = couponSnap.data() || {};
          const nextUsed = Number(c.used_count ?? 0) + 1;
          const limit = Number(c.usage_limit ?? 0);
          tx.update(couponRef, {
            used_count: nextUsed,
            ...(limit > 0 && nextUsed >= limit ? { status: "expired" } : {}),
          });
          if (couponUserRef) {
            tx.set(couponUserRef, {
              codeId: discountCodeId,
              uid,
              bookingId,
              usedAt: admin.firestore.FieldValue.serverTimestamp(),
            });
          }
        }

        return {
          success: true,
          bookingId,
          status: "confirmed",
          amount: finalAmount,
          idempotentReplay: false,
        };
      });

      return res.status(200).json(result);
    } catch (err) {
      const status = err instanceof DomainError ? err.httpStatus : 500;
      return res.status(status).json({
        success: false,
        code: err instanceof DomainError ? err.code : "INTERNAL_ERROR",
        message: err instanceof DomainError ? err.message : "Confirmation failed.",
      });
    }
  }
);

/**
 * Authorized Admin-only Notification Broadcast Endpoint.
 * Prevents regular users from sending global FCM broadcasts.
 */
exports.adminSendNotification = onRequest(
  { region: REGION, maxInstances: 10, timeoutSeconds: 30 },
  async (req, res) => {
    setCors(req, res);
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

    const db = admin.firestore();
    try {
      const decoded = await authenticateUser(req);
      const canNotify =
        (await hasAdminPermission(db, decoded, "notifications.send")) ||
        (await hasAdminPermission(db, decoded, "bookings.edit"));
      if (!canNotify) {
        throw new DomainError("FORBIDDEN", "Admin notification permission required.", 403);
      }

      const { userId, userIds, title, body, type, data } = req.body || {};
      if (!title || !body) {
        throw new DomainError("INVALID_INPUT", "title and body are required.", 400);
      }
      const targetUserId = userId || (Array.isArray(userIds) ? "selected" : "all");

      const notifDoc = {
        userId: targetUserId,
        ...(Array.isArray(userIds) ? { userIds } : {}),
        type: String(type || "system"),
        title,
        body,
        data: data && typeof data === "object" ? data : {},
        priority: "high",
        status: { read: false, readAt: null, delivered: false },
        sentByAdmin: decoded.uid,
        fcmSent: true,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      };

      const docRef = await db.collection("notifications").add(notifDoc);
      const delivered = await sendFCMPush(notifDoc, docRef.id);
      if (delivered) {
        await docRef.update({
          "status.delivered": true,
          "status.deliveredAt": admin.firestore.FieldValue.serverTimestamp(),
        });
      }

      return res.status(200).json({ success: true, id: docRef.id, delivered });
    } catch (err) {
      const status = err instanceof DomainError ? err.httpStatus : 500;
      return res.status(status).json({
        success: false,
        code: err instanceof DomainError ? err.code : "INTERNAL_ERROR",
        message: err instanceof DomainError ? err.message : "Failed to send notification.",
      });
    }
  }
);

/**
 * Admin Schedule Update Guard.
 * Prevents reducing slot capacity below already-confirmed active reservations
 * and atomically bumps scheduleVersion to reject stale concurrent bookings.
 */
exports.adminUpdateDoctorSchedule = onRequest(
  { region: REGION, maxInstances: 10, timeoutSeconds: 20 },
  async (req, res) => {
    setCors(req, res);
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

    const db = admin.firestore();
    try {
      const decoded = await authenticateUser(req);
      const canEditDoctor = await hasAdminPermission(db, decoded, "doctors.edit");
      if (!canEditDoctor) {
        throw new DomainError("FORBIDDEN", "Doctor schedule edit permission required.", 403);
      }

      const { doctorId, maxBooking, isAvailable, scheduleUpdates } = req.body || {};
      if (!doctorId) {
        throw new DomainError("INVALID_INPUT", "doctorId is required.", 400);
      }

      const todayKey = normalizeDateKey(new Date());
      const doctorRef = db.collection("Doctors").doc(String(doctorId));

      // Check future slot capacities before allowing a capacity reduction
      if (maxBooking !== undefined) {
        const proposedMax = Number(maxBooking);
        if (!Number.isFinite(proposedMax) || proposedMax < 1) {
          throw new DomainError("INVALID_CAPACITY", "maxBooking must be >= 1.", 400);
        }
        const futureSlots = await db
          .collection("slot_capacities")
          .where("resourceId", "==", String(doctorId))
          .where("dateKey", ">=", todayKey)
          .get();

        const conflicts = [];
        for (const s of futureSlots.docs) {
          const sd = s.data() || {};
          if (Number(sd.bookedCount ?? 0) > proposedMax) {
            conflicts.push({
              dateKey: sd.dateKey,
              bookedCount: sd.bookedCount,
            });
          }
        }
        if (conflicts.length > 0) {
          throw new DomainError(
            "CAPACITY_BELOW_BOOKED",
            "Cannot reduce capacity below existing active reservations.",
            409,
            { conflicts }
          );
        }
      }

      const { result } = await runContendedTransaction(db, async (tx) => {
        const snap = await tx.get(doctorRef);
        if (!snap.exists) {
          throw new DomainError("DOCTOR_NOT_FOUND", "Doctor not found.", 404);
        }
        const curVersion = Number(snap.data()?.scheduleVersion ?? 1);
        const updates = {
          ...(scheduleUpdates && typeof scheduleUpdates === "object" ? scheduleUpdates : {}),
          ...(maxBooking !== undefined ? { maxBooking: Number(maxBooking) } : {}),
          ...(isAvailable !== undefined ? { isAvailable: Boolean(isAvailable) } : {}),
          scheduleVersion: curVersion + 1,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        };
        tx.update(doctorRef, updates);
        return { success: true, doctorId, scheduleVersion: curVersion + 1 };
      });

      return res.status(200).json(result);
    } catch (err) {
      const status = err instanceof DomainError ? err.httpStatus : 500;
      return res.status(status).json({
        success: false,
        code: err instanceof DomainError ? err.code : "INTERNAL_ERROR",
        message: err instanceof DomainError ? err.message : "Failed to update schedule.",
        ...(err instanceof DomainError && err.details ? { details: err.details } : {}),
      });
    }
  }
);

/**
 * Compliant Account Deletion Endpoint (Google Play / App Store / GDPR Art. 17).
 * Requires recent auth (<= 15 min), deletes/anonymizes user PII, Storage files,
 * notifications, and deletes the Firebase Auth account.
 */
exports.deleteMyAccount = onRequest(
  { region: REGION, maxInstances: 10, timeoutSeconds: 60 },
  async (req, res) => {
    setCors(req, res);
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

    const db = admin.firestore();
    try {
      const decoded = await authenticateUser(req);
      const uid = decoded.uid;

      const authAgeSeconds = Math.floor(Date.now() / 1000) - (decoded.auth_time || 0);
      if (authAgeSeconds > 15 * 60) {
        throw new DomainError(
          "RECENT_AUTH_REQUIRED",
          "Please sign in again before deleting your account.",
          403
        );
      }

      // 1. Delete/anonymize Users documents matching uid
      const usersSnap = await db.collection("Users").where("uid", "==", uid).get();
      const batch = db.batch();
      for (const docSnap of usersSnap.docs) {
        batch.delete(docSnap.ref);
      }
      const directUserRef = db.collection("Users").doc(uid);
      batch.delete(directUserRef);

      // 2. Delete user's notifications (chunked up to 400)
      const notifsSnap = await db
        .collection("notifications")
        .where("userId", "==", uid)
        .limit(400)
        .get();
      for (const n of notifsSnap.docs) {
        batch.delete(n.ref);
      }

      // 3. Anonymize PII on historical bookings while preserving clinic accounting integrity
      const bookingsSnap = await db
        .collection("bookings")
        .where("userId", "==", uid)
        .limit(400)
        .get();
      for (const b of bookingsSnap.docs) {
        batch.update(b.ref, {
          "user.name": "Deleted User",
          "user.phone": { countryCode: "", number: "", full_phone: "" },
          userDeleted: true,
        });
      }

      await batch.commit();

      // 4. Purge user profile Storage folder (best-effort)
      try {
        await admin.storage().bucket().deleteFiles({ prefix: `users/${uid}/` });
      } catch {
        // Ignore if bucket prefix does not exist
      }

      // 5. Permanently delete Firebase Auth user
      await admin.auth().deleteUser(uid);

      logMetric({ operation: "deleteMyAccount", outcome: "success" });
      return res.status(200).json({ success: true });
    } catch (err) {
      const status = err instanceof DomainError ? err.httpStatus : 500;
      return res.status(status).json({
        success: false,
        code: err instanceof DomainError ? err.code : "INTERNAL_ERROR",
        message: err instanceof DomainError ? err.message : "Account deletion failed.",
      });
    }
  }
);

module.exports._internals = {
  buildSlotKey,
  normalizeDateKey,
  CANONICAL_TRANSITIONS,
  validateExternalLink,
  generateBookingId,
};
