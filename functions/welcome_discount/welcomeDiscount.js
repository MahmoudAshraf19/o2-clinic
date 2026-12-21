const admin = require("firebase-admin");
const crypto = require("crypto");
const { onRequest } = require("firebase-functions/v2/https");
const { onDocumentUpdated } = require("firebase-functions/v2/firestore");

if (!admin.apps.length) {
  admin.initializeApp();
}

const WELCOME_DOC_PATH = "app_constants/welcome_discount";
const DEVICE_CLAIMS_COL = "welcome_device_claims";
const ACCOUNT_CLAIMS_COL = "welcome_account_claims";
const TRANSACTIONS_COL = "welcome_transactions";
const AUDIT_LOGS_COL = "audit_logs";

// ─────────────────────────── Pure Business Logic ────────────────────────────

function computeDeviceHash(rawDeviceSignal, platform = "unknown") {
  const secret = process.env.WELCOME_DEVICE_HMAC_SECRET || "o2-clinic-welcome-v1";
  const normalized = `${String(platform).toLowerCase()}:${String(rawDeviceSignal || "").trim()}`;
  return crypto.createHmac("sha256", secret).update(normalized).digest("hex");
}

function toDateOrNull(val) {
  if (!val) return null;
  if (typeof val.toDate === "function") return val.toDate();
  const d = new Date(val);
  return Number.isNaN(d.getTime()) ? null : d;
}

function evaluateCampaignStatus(campaign, now = new Date()) {
  if (!campaign || campaign.enabled !== true) {
    return { ok: false, reason: "campaign_disabled" };
  }
  const startDate = toDateOrNull(campaign.start_date);
  if (startDate && now < startDate) {
    return { ok: false, reason: "campaign_not_started" };
  }
  const endDate = toDateOrNull(campaign.end_date);
  if (endDate && now > endDate) {
    return { ok: false, reason: "campaign_expired" };
  }
  const maxClaims = Number(campaign.max_claims || 0);
  const claimsCount = Number(campaign.claims_count || 0);
  if (maxClaims > 0 && claimsCount >= maxClaims) {
    return { ok: false, reason: "campaign_limit_reached" };
  }
  return { ok: true, reason: "active" };
}

function calculateWelcomeDiscount({
  remainingBalance,
  bookingPrice,
  serviceType,
  campaign,
  now = new Date(),
}) {
  if (!campaign || campaign.enabled !== true) {
    return { eligible: false, reason: "campaign_disabled", discountAmount: 0, finalAmount: bookingPrice, remainingAfter: remainingBalance };
  }

  const endDate = toDateOrNull(campaign.end_date);
  if (endDate && now > endDate) {
    return { eligible: false, reason: "campaign_expired", discountAmount: 0, finalAmount: bookingPrice, remainingAfter: remainingBalance };
  }

  const applicable = Array.isArray(campaign.applicable_services) ? campaign.applicable_services : [];
  if (applicable.length > 0 && !applicable.includes(serviceType)) {
    return { eligible: false, reason: "service_not_eligible", discountAmount: 0, finalAmount: bookingPrice, remainingAfter: remainingBalance };
  }

  const minPrice = Number(campaign.minimum_booking_price || 0);
  if (minPrice > 0 && bookingPrice < minPrice) {
    return { eligible: false, reason: "below_minimum_booking_price", discountAmount: 0, finalAmount: bookingPrice, remainingAfter: remainingBalance };
  }

  const balance = Math.max(0, Number(remainingBalance || 0));
  if (balance <= 0) {
    return { eligible: false, reason: "no_remaining_balance", discountAmount: 0, finalAmount: bookingPrice, remainingAfter: 0 };
  }

  let rawDiscount = 0;
  if (campaign.discount_type === "percentage") {
    const pct = Math.min(100, Math.max(0, Number(campaign.amount || 0)));
    rawDiscount = (bookingPrice * pct) / 100;
    const maxCap = Number(campaign.maximum_discount_amount || 0);
    if (maxCap > 0) rawDiscount = Math.min(rawDiscount, maxCap);
    rawDiscount = Math.min(rawDiscount, balance);
  } else {
    rawDiscount = Math.min(balance, bookingPrice);
  }

  const discountAmount = Math.round(rawDiscount * 100) / 100;
  const finalAmount = Math.max(0, Math.round((bookingPrice - discountAmount) * 100) / 100);
  const mode = campaign.consumption_mode === "single_use" ? "single_use" : "carry_over";
  const remainingAfter = mode === "single_use" ? 0 : Math.max(0, Math.round((balance - discountAmount) * 100) / 100);

  return {
    eligible: discountAmount > 0,
    reason: "applied",
    discountAmount,
    finalAmount,
    remainingAfter,
  };
}

// ─────────────────────────── Integrity & Auth ───────────────────────────────

function buildAppleDeviceCheckJwt({ teamId, keyId, privateKeyPem }) {
  const header = Buffer.from(JSON.stringify({ alg: "ES256", kid: keyId, typ: "JWT" })).toString("base64url");
  const now = Math.floor(Date.now() / 1000);
  const payload = Buffer.from(JSON.stringify({ iss: teamId, iat: now })).toString("base64url");
  const signingInput = `${header}.${payload}`;
  const sign = crypto.createSign("SHA256");
  sign.update(signingInput);
  sign.end();
  const derSig = sign.sign({ key: privateKeyPem.replace(/\\n/g, "\n"), dsaEncoding: "ieee-p1363" });
  return `${signingInput}.${derSig.toString("base64url")}`;
}

async function callAppleDeviceCheck(endpoint, body, jwt) {
  const baseUrl =
    process.env.APPLE_DEVICECHECK_USE_SANDBOX === "true"
      ? "https://api.development.devicecheck.apple.com"
      : "https://api.devicecheck.apple.com";

  const resp = await fetch(`${baseUrl}/v1/${endpoint}`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${jwt}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(8000),
  });
  return resp;
}

async function verifyDeviceIntegrity({ platform, integrityToken, deviceCheckToken }) {
  // Android Play Integrity API (requires Play Console link & PLAY_INTEGRITY_ENABLED=true)
  if (platform === "android" && integrityToken && process.env.PLAY_INTEGRITY_ENABLED === "true") {
    try {
      const pkg = process.env.PLAY_INTEGRITY_PACKAGE_NAME || "com.o2clinic.platform";
      const credential = admin.credential.applicationDefault();
      const tokenObj = await credential.getAccessToken();
      const resp = await fetch(
        `https://playintegrity.googleapis.com/v1/${pkg}:decodeIntegrityToken`,
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${tokenObj.access_token}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({ integrityToken }),
          signal: AbortSignal.timeout(8000),
        }
      );
      if (resp.ok) {
        const json = await resp.json();
        const payload = json.tokenPayloadExternal || {};
        const verdicts = payload.deviceIntegrity?.deviceRecognitionVerdict || [];
        const isDeviceOk =
          verdicts.includes("MEETS_DEVICE_INTEGRITY") ||
          verdicts.includes("MEETS_STRONG_INTEGRITY");
        return {
          attested: true,
          passed: isDeviceOk,
          verdict: verdicts.join(",") || "NONE",
          deviceRecall: payload.deviceRecall || null,
        };
      }
    } catch (err) {
      console.warn("[verifyDeviceIntegrity] Play Integrity check error:", err.message);
    }
  }

  // iOS Apple DeviceCheck API (requires APPLE_TEAM_ID, APPLE_DEVICECHECK_KEY_ID, APPLE_DEVICECHECK_PRIVATE_KEY)
  if (platform === "ios" && deviceCheckToken) {
    const teamId = process.env.APPLE_TEAM_ID || "";
    const keyId = process.env.APPLE_DEVICECHECK_KEY_ID || "";
    const privateKeyPem = process.env.APPLE_DEVICECHECK_PRIVATE_KEY || "";

    if (!teamId || !keyId || !privateKeyPem) {
      return {
        attested: false,
        passed: false,
        verdict: "apple_devicecheck_unconfigured",
        deviceRecall: null,
      };
    }

    try {
      const jwt = buildAppleDeviceCheckJwt({ teamId, keyId, privateKeyPem });
      const txId = crypto.randomUUID();
      const timestamp = Date.now();

      const queryResp = await callAppleDeviceCheck(
        "query_two_bits",
        { device_token: deviceCheckToken, transaction_id: txId, timestamp },
        jwt
      );

      if (queryResp.status === 200) {
        const data = await queryResp.json();
        const alreadyClaimed = data.bit0 === true;
        if (!alreadyClaimed) {
          // Mark bit0=true idempotently on Apple's servers for this physical device
          await callAppleDeviceCheck(
            "update_two_bits",
            {
              device_token: deviceCheckToken,
              transaction_id: crypto.randomUUID(),
              timestamp: Date.now(),
              bit0: true,
              bit1: Boolean(data.bit1),
            },
            jwt
          ).catch(() => {});
        }
        return {
          attested: true,
          passed: !alreadyClaimed,
          verdict: alreadyClaimed ? "APPLE_DEVICECHECK_ALREADY_CLAIMED" : "APPLE_DEVICECHECK_VALID",
          deviceRecall: { bit0: Boolean(data.bit0), bit1: Boolean(data.bit1) },
        };
      }

      if (queryResp.status === 404 || (await queryResp.text()).includes("Missing")) {
        // First time Apple sees this device token: set bit0=true and pass
        const updateResp = await callAppleDeviceCheck(
          "update_two_bits",
          {
            device_token: deviceCheckToken,
            transaction_id: crypto.randomUUID(),
            timestamp: Date.now(),
            bit0: true,
            bit1: false,
          },
          jwt
        );
        return {
          attested: updateResp.ok,
          passed: updateResp.ok,
          verdict: updateResp.ok ? "APPLE_DEVICECHECK_NEW_DEVICE" : `APPLE_DEVICECHECK_HTTP_${updateResp.status}`,
          deviceRecall: null,
        };
      }

      return {
        attested: false,
        passed: false,
        verdict: `APPLE_DEVICECHECK_HTTP_${queryResp.status}`,
        deviceRecall: null,
      };
    } catch (err) {
      console.warn("[verifyDeviceIntegrity] Apple DeviceCheck error:", err.message);
      return {
        attested: false,
        passed: false,
        verdict: "apple_devicecheck_error",
        deviceRecall: null,
      };
    }
  }

  return {
    attested: false,
    passed: false,
    verdict: "fallback_unattested",
    deviceRecall: null,
  };
}

async function authenticateBearerUser(req) {
  const authHeader = req.headers.authorization || "";
  if (!authHeader.startsWith("Bearer ")) {
    throw new Error("UNAUTHENTICATED");
  }
  const idToken = authHeader.slice(7).trim();
  const decoded = await admin.auth().verifyIdToken(idToken);
  if (decoded?.firebase?.sign_in_provider === "anonymous") {
    throw new Error("ANONYMOUS_NOT_ALLOWED");
  }
  return decoded;
}

function setCors(res) {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Methods", "POST, OPTIONS");
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
}

// ───────────────────── 1. Check & Claim Welcome Discount ────────────────────

exports.checkAndClaimWelcomeDiscount = onRequest(
  { region: "us-central1" },
  async (req, res) => {
    setCors(res);
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

    let decoded;
    try {
      decoded = await authenticateBearerUser(req);
    } catch {
      return res.status(401).json({ status: "unauthenticated", message: "Authentication required" });
    }

    const uid = decoded.uid;
    const {
      deviceSignal,
      platform = "unknown",
      integrityToken = null,
      deviceCheckToken = null,
      claimIfEligible = true,
    } = req.body || {};

    if (!deviceSignal || String(deviceSignal).trim().length < 6) {
      return res.status(400).json({ status: "invalid_device", message: "Valid device signal required" });
    }

    const db = admin.firestore();
    const deviceHash = computeDeviceHash(deviceSignal, platform);
    const shortDeviceRef = deviceHash.slice(0, 12);

    const integrity = await verifyDeviceIntegrity({
      platform,
      integrityToken,
      deviceCheckToken,
    });

    try {
      const result = await db.runTransaction(async (tx) => {
        const campaignRef = db.doc(WELCOME_DOC_PATH);
        const deviceRef = db.collection(DEVICE_CLAIMS_COL).doc(deviceHash);
        const accountRef = db.collection(ACCOUNT_CLAIMS_COL).doc(uid);

        const [campaignSnap, deviceSnap, accountSnap] = await Promise.all([
          tx.get(campaignRef),
          tx.get(deviceRef),
          tx.get(accountRef),
        ]);

        const campaign = campaignSnap.exists ? campaignSnap.data() : null;

        // If user already holds a valid claim, return it immediately
        if (accountSnap.exists) {
          const acc = accountSnap.data();
          return {
            status: acc.status === "revoked"
              ? "revoked"
              : Number(acc.remaining_balance || 0) > 0
                ? "available"
                : "used",
            claim: acc,
            campaign,
          };
        }

        const campaignCheck = evaluateCampaignStatus(campaign);
        if (!campaignCheck.ok) {
          return { status: campaignCheck.reason, claim: null, campaign };
        }

        if (campaign.require_strict_attestation === true && (!integrity.attested || !integrity.passed)) {
          return { status: "verification_failed", claim: null, campaign };
        }
        if (integrity.attested && !integrity.passed) {
          return { status: "verification_failed", claim: null, campaign };
        }

        // Anti-abuse check 1: Physical device already claimed
        if (campaign.one_per_device !== false && deviceSnap.exists) {
          const dev = deviceSnap.data();
          if (dev.status !== "restored") {
            tx.set(campaignRef, {
              rejected_duplicates_count: admin.firestore.FieldValue.increment(1),
            }, { merge: true });
            tx.set(db.collection(AUDIT_LOGS_COL).doc(), {
              action: "welcome_discount.duplicate_device_rejected",
              uid,
              device_ref: shortDeviceRef,
              original_uid: dev.uid || null,
              createdAt: admin.firestore.FieldValue.serverTimestamp(),
            });
            return { status: "device_already_claimed", claim: null, campaign };
          }
        }

        if (!claimIfEligible) {
          return { status: "eligible_unclaimed", claim: null, campaign };
        }

        const initialAmount = Number(campaign.amount || 0);
        const validityDays = Number(campaign.validity_days || 0);
        const expiresAt = validityDays > 0
          ? admin.firestore.Timestamp.fromDate(new Date(Date.now() + validityDays * 86400000))
          : campaign.end_date
            ? admin.firestore.Timestamp.fromDate(toDateOrNull(campaign.end_date))
            : null;

        const accountClaim = {
          uid,
          email: decoded.email || null,
          device_ref: shortDeviceRef,
          device_hash: deviceHash,
          platform,
          initial_amount: initialAmount,
          remaining_balance: initialAmount,
          redeemed_amount: 0,
          discount_type: campaign.discount_type || "fixed",
          consumption_mode: campaign.consumption_mode || "carry_over",
          applicable_services: campaign.applicable_services || [],
          status: "available",
          verification_status: integrity.verdict,
          claimed_at: admin.firestore.FieldValue.serverTimestamp(),
          expires_at: expiresAt,
        };

        tx.set(accountRef, accountClaim);
        tx.set(deviceRef, {
          device_hash: deviceHash,
          device_ref: shortDeviceRef,
          platform,
          uid,
          status: "claimed",
          verification_status: integrity.verdict,
          first_verified_at: admin.firestore.FieldValue.serverTimestamp(),
          claimed_at: admin.firestore.FieldValue.serverTimestamp(),
        });
        tx.set(campaignRef, {
          claims_count: admin.firestore.FieldValue.increment(1),
        }, { merge: true });
        tx.set(db.collection(TRANSACTIONS_COL).doc(), {
          type: "claim",
          uid,
          device_ref: shortDeviceRef,
          amount: initialAmount,
          remaining_after: initialAmount,
          status: "completed",
          created_at: admin.firestore.FieldValue.serverTimestamp(),
        });
        tx.set(db.collection(AUDIT_LOGS_COL).doc(), {
          action: "welcome_discount.claimed",
          uid,
          device_ref: shortDeviceRef,
          amount: initialAmount,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        return { status: "claimed_now", claim: accountClaim, campaign };
      });

      return res.status(200).json(result);
    } catch (err) {
      console.error("[checkAndClaimWelcomeDiscount] Error:", err);
      return res.status(500).json({ status: "server_error", message: err.message });
    }
  }
);

// ───────────────────── 2. Atomic Redemption on Booking ──────────────────────

exports.redeemWelcomeDiscount = onRequest(
  { region: "us-central1" },
  async (req, res) => {
    setCors(res);
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

    let decoded;
    try {
      decoded = await authenticateBearerUser(req);
    } catch {
      return res.status(401).json({ status: "unauthenticated" });
    }

    const uid = decoded.uid;
    const { bookingId } = req.body || {};
    if (!bookingId || typeof bookingId !== "string") {
      return res.status(400).json({ status: "invalid_request" });
    }

    const db = admin.firestore();
    try {
      const result = await db.runTransaction(async (tx) => {
        const campaignRef = db.doc(WELCOME_DOC_PATH);
        const accountRef = db.collection(ACCOUNT_CLAIMS_COL).doc(uid);
        const bookingRef = db.collection("bookings").doc(bookingId);
        const txId = `redeem_${bookingId}`;
        const txRef = db.collection(TRANSACTIONS_COL).doc(txId);

        const [campaignSnap, accountSnap, bookingSnap, existingTx] = await Promise.all([
          tx.get(campaignRef),
          tx.get(accountRef),
          tx.get(bookingRef),
          tx.get(txRef),
        ]);

        if (!bookingSnap.exists) {
          return { status: "booking_not_found", discountAmount: 0, finalAmount: 0 };
        }
        const bookingData = bookingSnap.data() || {};
        const bookingOwner = bookingData.user?.userId || bookingData.userId;
        if (bookingOwner !== uid) {
          return { status: "forbidden", discountAmount: 0, finalAmount: 0 };
        }
        const bookingPrice = Number(
          bookingData.payment?.original_amount ??
            bookingData.pricing?.original ??
            bookingData.payment?.amount ??
            0
        );
        const serviceType = String(bookingData.type || "clinical");
        if (!Number.isFinite(bookingPrice) || bookingPrice < 0) {
          return { status: "invalid_booking_price", discountAmount: 0, finalAmount: 0 };
        }

        // Idempotency guard: never redeem twice for the same bookingId
        if (existingTx.exists) {
          return { status: "already_redeemed_for_booking", ...existingTx.data() };
        }
        if (!accountSnap.exists) {
          return { status: "no_claim", discountAmount: 0, finalAmount: bookingPrice };
        }

        const claim = accountSnap.data();
        if (claim.status === "revoked") {
          return { status: "revoked", discountAmount: 0, finalAmount: bookingPrice };
        }
        const expiresAt = toDateOrNull(claim.expires_at);
        if (expiresAt && new Date() > expiresAt) {
          tx.update(accountRef, { status: "expired" });
          return { status: "expired", discountAmount: 0, finalAmount: bookingPrice };
        }

        const campaign = campaignSnap.exists ? campaignSnap.data() : null;
        const calc = calculateWelcomeDiscount({
          remainingBalance: claim.remaining_balance,
          bookingPrice,
          serviceType,
          campaign,
        });

        if (!calc.eligible) {
          return { status: calc.reason, discountAmount: 0, finalAmount: bookingPrice };
        }

        const nextStatus = calc.remainingAfter <= 0 ? "redeemed" : "partial";
        tx.update(accountRef, {
          remaining_balance: calc.remainingAfter,
          redeemed_amount: admin.firestore.FieldValue.increment(calc.discountAmount),
          status: nextStatus,
          last_redeemed_at: admin.firestore.FieldValue.serverTimestamp(),
        });

        tx.set(campaignRef, {
          redemptions_count: admin.firestore.FieldValue.increment(1),
          total_redeemed_amount: admin.firestore.FieldValue.increment(calc.discountAmount),
        }, { merge: true });

        const txRecord = {
          id: txId,
          type: "redemption",
          uid,
          device_ref: claim.device_ref || null,
          booking_id: bookingId,
          service_type: serviceType || "unknown",
          original_amount: bookingPrice,
          discount_amount: calc.discountAmount,
          final_amount: calc.finalAmount,
          remaining_after: calc.remainingAfter,
          status: "completed",
          created_at: admin.firestore.FieldValue.serverTimestamp(),
        };
        tx.set(txRef, txRecord);

        return { status: "redeemed", ...txRecord };
      });

      return res.status(200).json(result);
    } catch (err) {
      console.error("[redeemWelcomeDiscount] Error:", err);
      return res.status(500).json({ status: "server_error", message: err.message });
    }
  }
);

// ───────────────── 3. Refund on Booking Cancellation ────────────────────────
// NOTE: Welcome-discount refunds are now executed atomically inside
// `cancelBookingAtomic` and `transitionBookingStatus` in
// `functions/booking/reservationEngine.js`. The global `bookings/{bookingId}`
// `onDocumentUpdated` trigger (`onBookingStatusWelcomeRefund`) was removed to
// eliminate unnecessary Cloud Function invocations on every booking update.

// ───────────────────── 4. Admin Revoke / Restore Action ─────────────────────

exports.adminManageWelcomeClaim = onRequest(
  { region: "us-central1" },
  async (req, res) => {
    setCors(res);
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") return res.status(405).json({ error: "Method not allowed" });

    let decoded;
    try {
      decoded = await authenticateBearerUser(req);
    } catch {
      return res.status(401).json({ error: "Authentication required" });
    }

    const db = admin.firestore();
    let isAdmin = decoded.admin === true || decoded.role === "super_admin";
    if (!isAdmin) {
      const uidAdmin = await db.collection("Admins").doc(decoded.uid).get();
      if (uidAdmin.exists && uidAdmin.data()?.status !== "disabled") {
        isAdmin = true;
      } else if (decoded.email && decoded.email_verified === true) {
        const adminCheck = await db
          .collection("Admins")
          .where("email", "==", decoded.email)
          .limit(1)
          .get();
        isAdmin = !adminCheck.empty && adminCheck.docs[0].data()?.status !== "disabled";
      }
    }
    if (!isAdmin) {
      return res.status(403).json({ error: "Admin permission required" });
    }

    const { uid, action, reason = "" } = req.body || {};
    if (!uid || !["revoke", "restore"].includes(action)) {
      return res.status(400).json({ error: "uid and valid action (revoke|restore) required" });
    }

    try {
      await db.runTransaction(async (tx) => {
        const accountRef = db.collection(ACCOUNT_CLAIMS_COL).doc(uid);
        const accountSnap = await tx.get(accountRef);
        if (!accountSnap.exists) {
          const notFoundErr = new Error("Claim not found");
          notFoundErr.statusCode = 404;
          throw notFoundErr;
        }

        const claim = accountSnap.data();
        if (action === "revoke") {
          tx.update(accountRef, {
            status: "revoked",
            remaining_balance: 0,
            revoked_at: admin.firestore.FieldValue.serverTimestamp(),
            revoked_by: decoded.email || decoded.uid,
          });
        } else {
          const initial = Number(claim.initial_amount || 0);
          tx.update(accountRef, {
            status: "available",
            remaining_balance: initial,
            redeemed_amount: 0,
            restored_at: admin.firestore.FieldValue.serverTimestamp(),
            restored_by: decoded.email || decoded.uid,
          });
          if (claim.device_hash) {
            tx.set(
              db.collection(DEVICE_CLAIMS_COL).doc(claim.device_hash),
              { status: "restored" },
              { merge: true }
            );
          }
        }

        tx.set(db.collection(AUDIT_LOGS_COL).doc(), {
          action: `welcome_discount.${action}`,
          target_uid: uid,
          actor: decoded.email || decoded.uid,
          reason,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      });
      return res.status(200).json({ ok: true });
    } catch (err) {
      const code = err?.statusCode || 500;
      return res.status(code).json({
        error: code === 404 ? "Claim not found" : "Failed to manage welcome claim",
      });
    }
  }
);

module.exports = {
  ...exports,
  computeDeviceHash,
  evaluateCampaignStatus,
  calculateWelcomeDiscount,
};
