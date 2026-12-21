"use strict";

const { HttpsError } = require("firebase-functions/v2/https");

/**
 * Redacts PII and secrets from error strings before server-side logging.
 */
function redactSensitive(raw) {
  let text = String(raw || "");
  text = text.replace(
    /[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/g,
    "[REDACTED_EMAIL]"
  );
  text = text.replace(
    /Bearer\s+[A-Za-z0-9\-._~+/]+=*/gi,
    "Bearer [REDACTED_TOKEN]"
  );
  text = text.replace(/AIza[0-9A-Za-z\-_]{20,}/g, "[REDACTED_API_KEY]");
  text = text.replace(
    /eyJ[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]*/g,
    "[REDACTED_JWT]"
  );
  text = text.replace(/(?<!\w)\+?\d[\d\s\-()]{6,}\d(?!\w)/g, "[REDACTED_PHONE]");
  return text.slice(0, 500);
}

const HTTP_STATUS_BY_CODE = {
  "invalid-argument": 400,
  unauthenticated: 401,
  "permission-denied": 403,
  "not-found": 404,
  "already-exists": 409,
  aborted: 409,
  "failed-precondition": 412,
  "resource-exhausted": 429,
  cancelled: 499,
  internal: 500,
  unavailable: 503,
  "deadline-exceeded": 504,
};

const SAFE_CLIENT_MESSAGES = {
  "invalid-argument": "Invalid request parameters.",
  unauthenticated: "Authentication is required.",
  "permission-denied": "You do not have permission for this action.",
  "not-found": "Requested resource was not found.",
  "already-exists": "This resource already exists.",
  aborted: "Operation conflicted with another request. Please retry.",
  "failed-precondition": "Operation precondition was not met.",
  "resource-exhausted": "Too many requests. Please try again later.",
  cancelled: "Request was cancelled.",
  unavailable: "Service is temporarily unavailable.",
  "deadline-exceeded": "The request timed out. Please try again.",
  internal: "An unexpected server error occurred.",
};

/**
 * Normalizes any thrown error into a standard { code, status, message }
 * without leaking stack traces, database paths, or secrets.
 */
function normalizeError(err) {
  if (err instanceof HttpsError) {
    const code = HTTP_STATUS_BY_CODE[err.code] ? err.code : "internal";
    return {
      code,
      status: HTTP_STATUS_BY_CODE[code] || 500,
      message: err.message || SAFE_CLIENT_MESSAGES[code],
    };
  }

  const name = String(err?.name || "");
  const rawCode = String(err?.code || "").toLowerCase();

  if (name === "TimeoutError" || name === "AbortError" || rawCode.includes("deadline-exceeded")) {
    return {
      code: "deadline-exceeded",
      status: 504,
      message: SAFE_CLIENT_MESSAGES["deadline-exceeded"],
    };
  }
  if (rawCode.includes("permission-denied")) {
    return {
      code: "permission-denied",
      status: 403,
      message: SAFE_CLIENT_MESSAGES["permission-denied"],
    };
  }
  if (rawCode.includes("already-exists") || rawCode.includes("aborted")) {
    return {
      code: "aborted",
      status: 409,
      message: SAFE_CLIENT_MESSAGES.aborted,
    };
  }
  if (rawCode.includes("not-found")) {
    return {
      code: "not-found",
      status: 404,
      message: SAFE_CLIENT_MESSAGES["not-found"],
    };
  }
  if (rawCode.includes("unavailable")) {
    return {
      code: "unavailable",
      status: 503,
      message: SAFE_CLIENT_MESSAGES.unavailable,
    };
  }

  return {
    code: "internal",
    status: 500,
    message: SAFE_CLIENT_MESSAGES.internal,
  };
}

function logSafeError(fnName, err, extra = {}) {
  const norm = normalizeError(err);
  console.error(
    JSON.stringify({
      severity: norm.status >= 500 ? "ERROR" : "WARNING",
      function: fnName,
      code: norm.code,
      status: norm.status,
      detail: redactSensitive(err?.message || err),
      ...extra,
    })
  );
  return norm;
}

function sendHttpError(res, fnName, err) {
  const norm = logSafeError(fnName, err);
  return res.status(norm.status).json({
    success: false,
    code: norm.code.toUpperCase().replace(/-/g, "_"),
    message: norm.message,
  });
}

module.exports = {
  redactSensitive,
  normalizeError,
  logSafeError,
  sendHttpError,
  HTTP_STATUS_BY_CODE,
};
