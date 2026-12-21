"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const { HttpsError } = require("firebase-functions/v2/https");
const {
  redactSensitive,
  normalizeError,
  sendHttpError,
} = require("../helpers/errorHandler");

test("redactSensitive strips emails, phones, tokens, and API keys", () => {
  const raw =
    "Failed for user@example.com phone +970599123456 token Bearer abc.def.ghi key AIzaSyD12345678901234567890";
  const safe = redactSensitive(raw);
  assert.equal(safe.includes("user@example.com"), false);
  assert.equal(safe.includes("+970599123456"), false);
  assert.equal(safe.includes("abc.def.ghi"), false);
  assert.equal(safe.includes("AIzaSyD12345678901234567890"), false);
  assert.equal(safe.includes("[REDACTED_EMAIL]"), true);
  assert.equal(safe.includes("[REDACTED_PHONE]"), true);
  assert.equal(safe.includes("[REDACTED_API_KEY]"), true);
});

test("normalizeError maps TimeoutError to 504 deadline-exceeded", () => {
  const err = new Error("aborted");
  err.name = "TimeoutError";
  const norm = normalizeError(err);
  assert.equal(norm.code, "deadline-exceeded");
  assert.equal(norm.status, 504);
});

test("normalizeError preserves HttpsError status and hides unknown internals", () => {
  const httpsErr = new HttpsError("permission-denied", "Access denied");
  const norm1 = normalizeError(httpsErr);
  assert.equal(norm1.code, "permission-denied");
  assert.equal(norm1.status, 403);

  const internalErr = new Error("SELECT * FROM secret_table failed");
  const norm2 = normalizeError(internalErr);
  assert.equal(norm2.code, "internal");
  assert.equal(norm2.status, 500);
  assert.equal(norm2.message.includes("secret_table"), false);
});

test("sendHttpError never returns HTTP 200 on failure", () => {
  let sentStatus = 0;
  let sentBody = null;
  const mockRes = {
    status(code) {
      sentStatus = code;
      return this;
    },
    json(body) {
      sentBody = body;
      return this;
    },
  };
  sendHttpError(mockRes, "testFn", new Error("db crash"));
  assert.equal(sentStatus, 500);
  assert.equal(sentBody.success, false);
  assert.equal(sentBody.code, "INTERNAL");
});
