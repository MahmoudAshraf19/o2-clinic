"use strict";

const admin = require("firebase-admin");
const { onRequest } = require("firebase-functions/v2/https");
const { sendHttpError } = require("../helpers/errorHandler");

if (!admin.apps.length) {
  admin.initializeApp();
}

const _rateMap = new Map();
const WINDOW_MS = 60 * 1000;
const MAX_REQ_PER_MIN = 20;

function checkRateLimit(uid) {
  const now = Date.now();
  const entry = _rateMap.get(uid);
  if (!entry || now > entry.resetAt) {
    _rateMap.set(uid, { count: 1, resetAt: now + WINDOW_MS });
    return true;
  }
  if (entry.count >= MAX_REQ_PER_MIN) return false;
  entry.count += 1;
  return true;
}

function isValidCoord(lat, lng) {
  return (
    Number.isFinite(lat) &&
    Number.isFinite(lng) &&
    lat >= -90 &&
    lat <= 90 &&
    lng >= -180 &&
    lng <= 180
  );
}

/**
 * Authenticated, rate-limited proxy for Google Directions API.
 * Keeps the server Directions API key out of the Flutter client binary.
 */
exports.getDirectionsRoute = onRequest(
  { region: "us-central1", maxInstances: 10, timeoutSeconds: 15 },
  async (req, res) => {
    res.set("Access-Control-Allow-Origin", "*");
    res.set("Access-Control-Allow-Methods", "POST, OPTIONS");
    res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
    if (req.method === "OPTIONS") return res.status(204).send("");
    if (req.method !== "POST") {
      return res.status(405).json({ success: false, message: "Method not allowed" });
    }

    const authHeader = req.headers.authorization || "";
    if (!authHeader.startsWith("Bearer ")) {
      return res.status(401).json({ success: false, message: "Authentication required" });
    }

    let uid;
    try {
      const decoded = await admin.auth().verifyIdToken(authHeader.slice(7).trim());
      uid = decoded.uid;
    } catch {
      return res.status(401).json({ success: false, message: "Invalid auth token" });
    }

    if (!checkRateLimit(uid)) {
      return res.status(429).json({ success: false, message: "Too many route requests" });
    }

    const originLat = Number(req.body?.originLat);
    const originLng = Number(req.body?.originLng);
    const destLat = Number(req.body?.destLat);
    const destLng = Number(req.body?.destLng);

    if (!isValidCoord(originLat, originLng) || !isValidCoord(destLat, destLng)) {
      return res.status(400).json({ success: false, message: "Invalid coordinates" });
    }

    const apiKey = process.env.GOOGLE_MAPS_DIRECTIONS_API_KEY || "";
    if (!apiKey) {
      return res.status(503).json({
        success: false,
        code: "DIRECTIONS_NOT_CONFIGURED",
        message: "Directions service key is not configured on the server.",
      });
    }

    try {
      const url = new URL("https://maps.googleapis.com/maps/api/directions/json");
      url.searchParams.set("origin", `${originLat},${originLng}`);
      url.searchParams.set("destination", `${destLat},${destLng}`);
      url.searchParams.set("mode", "driving");
      url.searchParams.set("key", apiKey);

      const resp = await fetch(url.toString(), {
        signal: AbortSignal.timeout(8000),
      });
      const data = await resp.json();
      if (!resp.ok || data.status !== "OK" || !data.routes?.[0]?.overview_polyline?.points) {
        return res.status(502).json({
          success: false,
          code: data.status || "DIRECTIONS_FAILED",
          message: "Could not fetch directions route.",
        });
      }

      return res.status(200).json({
        success: true,
        polyline: data.routes[0].overview_polyline.points,
      });
    } catch (err) {
      return sendHttpError(res, "getDirectionsRoute", err);
    }
  }
);
