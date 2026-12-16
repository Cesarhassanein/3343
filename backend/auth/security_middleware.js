const path = require('path');
const tokenManager = require('./token_manager');
const config = require('../config');
const telegramService = require('../telegram/telegram_service');

const _rateBuckets = new Map();

// Periodic cleanup of expired rate-limit buckets every 5 minutes
setInterval(() => {
  const now = Date.now();
  for (const [k, bucket] of _rateBuckets.entries()) {
    if (now > bucket.resetAt) {
      _rateBuckets.delete(k);
    }
  }
}, 5 * 60 * 1000).unref();

function checkRateLimit(key, maxRequests, windowMs) {
  const now = Date.now();
  let bucket = _rateBuckets.get(key);
  if (!bucket || now > bucket.resetAt) {
    bucket = { count: 0, resetAt: now + windowMs };
    _rateBuckets.set(key, bucket);
  }
  bucket.count += 1;
  return {
    allowed: bucket.count <= maxRequests,
    remaining: Math.max(0, maxRequests - bucket.count),
    retryAfterSec: Math.ceil((bucket.resetAt - now) / 1000),
  };
}

function getCorsHeaders(req) {
  const origin = req && req.headers ? req.headers.origin : '';
  const rawAllowed = (process.env.ALLOWED_ORIGINS || '').trim();
  let allowOrigin = '*';
  if (rawAllowed && rawAllowed !== '*') {
    const allowedList = rawAllowed.split(',').map(s => s.trim()).filter(Boolean);
    if (origin && (allowedList.includes(origin) || /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/i.test(origin))) {
      allowOrigin = origin;
    } else if (!origin) {
      allowOrigin = allowedList[0] || '*';
    } else {
      allowOrigin = 'null';
    }
  }
  return {
    'Access-Control-Allow-Origin': allowOrigin,
    'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization, Range, X-File-Name, X-Category, X-Mime-Type, X-Owner-Username',
  };
}

async function getVerifiedAuth(req) {
  const authHeader = (req.headers['authorization'] || '').toString();
  if (!authHeader.startsWith('Bearer ')) return null;
  const token = authHeader.substring(7).trim();
  const payload = tokenManager.verifyAccessToken(token);
  if (!payload) return null;
  if (payload.sid) {
    const active = await tokenManager.isSessionActive(payload.sid);
    if (!active) return null;
  }
  return payload;
}

async function requireAuth(req, res, sendJson) {
  const auth = await getVerifiedAuth(req);
  if (!auth) {
    sendJson(res, 401, { ok: false, error: 'غير مصرح. يرجى تسجيل الدخول أولاً.' });
    return null;
  }
  return auth;
}

const ALLOWED_EXTENSIONS_BY_CATEGORY = {
  image: ['.jpg', '.jpeg', '.png', '.webp', '.gif'],
  avatar: ['.jpg', '.jpeg', '.png', '.webp'],
  reel: ['.mp4', '.mov', '.webm', '.m4v'],
  video: ['.mp4', '.mov', '.webm', '.m4v'],
  voice: ['.m4a', '.mp3', '.ogg', '.wav', '.aac', '.opus', '.webm'],
  audio: ['.m4a', '.mp3', '.ogg', '.wav', '.aac', '.opus'],
  document: ['.pdf', '.doc', '.docx', '.xls', '.xlsx', '.ppt', '.pptx', '.txt'],
};

const BLOCKED_EXTENSIONS = new Set([
  '.exe', '.sh', '.bat', '.cmd', '.msi', '.php', '.pl', '.py', '.js', '.vbs',
  '.apk', '.jar', '.dll', '.html', '.htm', '.svg', '.ps1', '.scr',
]);

function validateUpload(fileName, category, sizeBytes) {
  const cat = String(category || 'image').toLowerCase();
  if (!Object.prototype.hasOwnProperty.call(ALLOWED_EXTENSIONS_BY_CATEGORY, cat)) {
    return { ok: false, error: 'فئة الوسائط غير صالحة.' };
  }
  const cleanName = path.basename(String(fileName || 'file.bin')).replace(/[^a-zA-Z0-9._-]/g, '_');
  const ext = path.extname(cleanName).toLowerCase();
  if (BLOCKED_EXTENSIONS.has(ext)) {
    return { ok: false, error: 'نوع الملف غير مسموح به لأسباب أمنية.' };
  }
  const allowed = ALLOWED_EXTENSIONS_BY_CATEGORY[cat];
  if (ext && !allowed.includes(ext)) {
    return { ok: false, error: `امتداد الملف (${ext}) غير مسموح به لفئة (${cat}).` };
  }
  const maxBytes = (cat === 'video' || cat === 'reel') ? 50 * 1024 * 1024 : 25 * 1024 * 1024;
  if (sizeBytes <= 0 || sizeBytes > maxBytes) {
    return { ok: false, error: 'حجم الملف غير صالح أو يتجاوز الحد المسموح به.' };
  }
  return { ok: true, cleanName, ext, category: cat };
}

function logSecurityEvent(eventType, details = {}) {
  const entry = {
    ts: new Date().toISOString(),
    eventType,
    ...details,
  };
  console.log(`[SECURITY_AUDIT] ${JSON.stringify(entry)}`);
  try {
    const ch = config.telegram.channels.auditLogs;
    if (ch && telegramService.isConfigured()) {
      telegramService.callApi('sendMessage', {
        chat_id: ch,
        text: `🔐 [SECURITY_AUDIT] ${eventType}\n${JSON.stringify(details).slice(0, 1000)}`,
      }).catch(() => {});
    }
  } catch (_) {}
}

module.exports = {
  checkRateLimit,
  getCorsHeaders,
  getVerifiedAuth,
  requireAuth,
  validateUpload,
  logSecurityEvent,
};
