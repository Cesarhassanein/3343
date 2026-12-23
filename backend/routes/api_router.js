const url = require('url');
const fs = require('fs');
const path = require('path');
const mediaManager = require('../media/media_manager');
const agoraService = require('../agora/agora_service');
const telegramService = require('../telegram/telegram_service');
const webhookHandler = require('../telegram/webhook_handler');
const authManager = require('../auth/auth_manager');
const tokenManager = require('../auth/token_manager');
const socialManager = require('../social/social_manager');
const chatManager = require('../chat/chat_manager');
const adminManager = require('../admin/admin_manager');
const recBridge = require('../recommendations/rec_bridge');
const supabaseAdmin = require('../database/supabase_admin');
const config = require('../config');
const {
  checkRateLimit,
  getCorsHeaders,
  getVerifiedAuth,
  requireAuth,
  validateUpload,
  logSecurityEvent,
} = require('../auth/security_middleware');

// Helper to read JSON body (compatible with both raw HTTP streams and Vercel/Express parsed bodies)
function readJsonBody(req) {
  if (req.body !== undefined && req.body !== null) {
    if (typeof req.body === 'object') return Promise.resolve(req.body);
    try {
      return Promise.resolve(JSON.parse(req.body));
    } catch (_) {
      return Promise.resolve({});
    }
  }
  return new Promise((resolve, reject) => {
    let body = '';
    req.on('data', chunk => {
      body += chunk;
      if (body.length > 50 * 1024 * 1024) { // 50MB limit
        reject(new Error('Payload too large'));
      }
    });
    req.on('end', () => {
      if (!body) return resolve({});
      try {
        resolve(JSON.parse(body));
      } catch (err) {
        reject(new Error('Invalid JSON'));
      }
    });
    req.on('error', reject);
  });
}

// Helper to read raw binary stream directly into Buffer (bypasses Base64 and JSON parsing)
function readBinaryBody(req, maxSizeBytes = 50 * 1024 * 1024) {
  if (Buffer.isBuffer(req.body)) return Promise.resolve(req.body);

  return new Promise((resolve, reject) => {
    const chunks = [];
    let receivedBytes = 0;

    req.on('data', chunk => {
      receivedBytes += chunk.length;
      if (receivedBytes > maxSizeBytes) {
        req.destroy();
        reject(new Error(`حجم الملف يتجاوز الحد المسموح به (${Math.round(maxSizeBytes / (1024 * 1024))}MB)`));
        return;
      }
      chunks.push(chunk);
    });

    req.on('end', () => {
      resolve(Buffer.concat(chunks));
    });

    req.on('error', reject);
  });
}

function sendJson(res, statusCode, data, req = null) {
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=UTF-8',
    ...getCorsHeaders(req),
  });
  res.end(JSON.stringify(data));
}

function canAccessConversation(convId, conv, username) {
  const uname = String(username || '').replace(/^@/, '').trim().toLowerCase();
  if (!uname || !convId) return false;
  if (convId.startsWith('direct_')) {
    const parts = convId.substring('direct_'.length).split('_').map(p => p.toLowerCase());
    return parts.includes(uname);
  }
  if (!conv) return convId.startsWith('channel_') || convId.startsWith('group_');
  const banned = Array.isArray(conv.banned_usernames) ? conv.banned_usernames.map(m => String(m).toLowerCase()) : [];
  if (banned.includes(uname)) return false;
  if (conv.is_channel) return true;
  const owner = String(conv.owner_username || '').toLowerCase();
  const members = Array.isArray(conv.member_usernames) ? conv.member_usernames.map(m => String(m).toLowerCase()) : [];
  const admins = Array.isArray(conv.admin_usernames) ? conv.admin_usernames.map(m => String(m).toLowerCase()) : [];
  return owner === uname || members.includes(uname) || admins.includes(uname);
}

function canPostInConversation(convId, conv, username) {
  const uname = String(username || '').replace(/^@/, '').trim().toLowerCase();
  if (!canAccessConversation(convId, conv, uname)) return false;
  if (convId.startsWith('channel_') || (conv && conv.is_channel)) {
    if (!conv) return true; // Newly created channel being initialized by creator
    const owner = String(conv.owner_username || '').toLowerCase();
    const admins = Array.isArray(conv.admin_usernames) ? conv.admin_usernames.map(m => String(m).toLowerCase()) : [];
    return !owner || owner === uname || admins.includes(uname);
  }
  if (conv && Array.isArray(conv.restricted_usernames)) {
    const restricted = conv.restricted_usernames.map(m => String(m).toLowerCase());
    if (restricted.includes(uname)) return false;
  }
  return true;
}

class ApiRouter {
  async handle(req, res) {
    const parsedUrl = url.parse(req.url, true);
    const pathname = parsedUrl.pathname;
    const method = req.method.toUpperCase();

    // CORS preflight
    if (method === 'OPTIONS') {
      res.writeHead(204, {
        ...getCorsHeaders(req),
        'Access-Control-Max-Age': '86400',
      });
      res.end();
      return true;
    }

    // Only process /api routes
    if (!pathname.startsWith('/api/')) {
      return false;
    }

    const clientIp = req.headers['x-forwarded-for'] || req.socket.remoteAddress || '';
    const userAgent = req.headers['user-agent'] || '';

    try {
      // 1. Health check
      if (pathname === '/api/health' && (method === 'GET' || method === 'HEAD')) {
        sendJson(res, 200, {
          status: 'ok',
          service: 'Wadiq Backend Proxy',
          version: '2.0.0',
          storageProvider: config.storageProvider,
          telegramConfigured: config.telegram.isConfigured(),
          agoraConfigured: config.agora.isConfigured(),
          supabaseAdminConfigured: supabaseAdmin.isConfigured,
          queueStats: telegramService.queue.getStats(),
          timestamp: new Date().toISOString(),
        });
        return true;
      }

      // 1b. Public Feature Flags: GET /api/features
      if (pathname === '/api/features' && method === 'GET') {
        sendJson(res, 200, { ok: true, flags: adminManager.getFeatureFlags() });
        return true;
      }

      // 1c. Admin Auth & Dashboard API (Completely isolated from normal user auth)
      if (pathname === '/api/admin/login' && method === 'POST') {
        const rl = checkRateLimit(`admin_login:${clientIp}`, 5, 15 * 60 * 1000);
        if (!rl.allowed) {
          sendJson(res, 429, { ok: false, error: 'محاولات دخول إدارية كثيرة جداً.' });
          return true;
        }
        const body = await readJsonBody(req);
        try {
          const result = adminManager.loginAdmin(body.username, body.password);
          sendJson(res, 200, { ok: true, ...result });
        } catch (err) {
          logSecurityEvent('admin_login_failed', { ip: clientIp });
          sendJson(res, 401, { ok: false, error: err.message });
        }
        return true;
      }

      if (pathname.startsWith('/api/admin/')) {
        const admin = adminManager.verifyAdminToken(req);
        if (!admin) {
          logSecurityEvent('unauthorized_admin_access', { path: pathname, ip: clientIp });
          sendJson(res, 403, { ok: false, error: 'غير مصرح. صلاحيات الإدارة مطلوبة.' });
          return true;
        }
        if (pathname === '/api/admin/stats' && method === 'GET') {
          const stats = await adminManager.getStats();
          sendJson(res, 200, { ok: true, ...stats });
          return true;
        }
        if (pathname === '/api/admin/users' && method === 'GET') {
          const users = await adminManager.listUsers();
          sendJson(res, 200, { ok: true, users });
          return true;
        }
        if (pathname === '/api/admin/user-status' && method === 'POST') {
          const body = await readJsonBody(req);
          const status = await adminManager.setUserStatus(body.username, body.status, body.reason, admin.username);
          sendJson(res, 200, { ok: true, status });
          return true;
        }
        if (pathname === '/api/admin/feature-flags' && method === 'GET') {
          sendJson(res, 200, { ok: true, flags: adminManager.getFeatureFlags() });
          return true;
        }
        if (pathname === '/api/admin/feature-flags' && method === 'POST') {
          const body = await readJsonBody(req);
          const flags = adminManager.setFeatureFlag(body.key, body.enabled, admin.username);
          sendJson(res, 200, { ok: true, flags });
          return true;
        }
        if (pathname === '/api/admin/posts' && method === 'GET') {
          const posts = await adminManager.listPosts();
          sendJson(res, 200, { ok: true, posts });
          return true;
        }
        const admDelPost = pathname.match(/^\/api\/admin\/posts\/([^/]+)$/);
        if (admDelPost && method === 'DELETE') {
          await adminManager.deletePost(admDelPost[1], admin.username);
          sendJson(res, 200, { ok: true });
          return true;
        }
        if (pathname === '/api/admin/reels' && method === 'GET') {
          const reels = await adminManager.listReels();
          sendJson(res, 200, { ok: true, reels });
          return true;
        }
        const admDelReel = pathname.match(/^\/api\/admin\/reels\/([^/]+)$/);
        if (admDelReel && method === 'DELETE') {
          await adminManager.deleteReel(admDelReel[1], admin.username);
          sendJson(res, 200, { ok: true });
          return true;
        }
        if (pathname === '/api/admin/spaces' && method === 'GET') {
          const spaces = await chatManager.searchPublicSpaces('');
          sendJson(res, 200, { ok: true, spaces });
          return true;
        }
        if (pathname === '/api/admin/reports' && method === 'GET') {
          const reports = await adminManager.listReports();
          sendJson(res, 200, { ok: true, reports });
          return true;
        }
        if (pathname === '/api/admin/audit-logs' && method === 'GET') {
          sendJson(res, 200, { ok: true, logs: adminManager.auditLogs });
          return true;
        }
        sendJson(res, 404, { ok: false, error: 'Admin endpoint not found' });
        return true;
      }

      // 1b. In-App Auto Update: GET /api/app/version
      if (pathname === '/api/app/version' && method === 'GET') {
        const fs = require('fs');
        const path = require('path');
        const candidateApkPaths = [
          path.join(process.cwd(), 'downloads', 'app-release.apk'),
          path.join(__dirname, '..', '..', 'downloads', 'app-release.apk'),
          path.join(__dirname, '..', '..', 'build', 'web', 'downloads', 'app-release.apk'),
          path.join(__dirname, '..', '..', '3343', 'downloads', 'app-release.apk'),
        ];
        const hasApk = candidateApkPaths.some(p => fs.existsSync(p));

        const candidateIpaPaths = [
          path.join(process.cwd(), 'downloads', 'Wadiq.ipa'),
          path.join(__dirname, '..', '..', 'downloads', 'Wadiq.ipa'),
          path.join(__dirname, '..', '..', 'build', 'ios', 'iphoneos', 'Wadiq.ipa'),
          path.join(__dirname, '..', '..', '3343', 'downloads', 'Wadiq.ipa'),
        ];
        const hasIpa = candidateIpaPaths.some(p => fs.existsSync(p));

        const host = req.headers.host || '3343-rosy.vercel.app';
        const protocol = req.headers['x-forwarded-proto'] || (host.startsWith('localhost') ? 'http' : 'https');
        const baseUrl = `${protocol}://${host}`;

        // إذا لم يكن ملف الـ APK أو الرابط جاهزاً، يبقى رقم الإصدار مساوياً للنسخة الحالية (3) حتى لا يظهر إشعار للمستخدمين
        const effectiveVersionCode = hasApk ? 4 : 3;
        const effectiveVersionName = hasApk ? '1.0.4' : '1.0.3';

        sendJson(res, 200, {
          ok: true,
          latestVersion: effectiveVersionName,
          versionCode: effectiveVersionCode,
          hasApk: hasApk,
          hasIpa: hasIpa,
          downloadUrl: `${baseUrl}/downloads/app-release.apk`,
          directApkUrl: `${baseUrl}/downloads/app-release.apk`,
          ipaUrl: hasIpa ? `${baseUrl}/api/app/download/ipa` : '',
          releaseNotes: 'تحديث ودق الكبير v1.0.4 🚀\n- إضافة قسم إعدادات الريلز الشامل مع أذونات الخصوصية والمحذوف مؤخراً\n- إضافة تخصيص المراسلات والخلفيات والمجلدات\n- إصلاح حفظ وعرض التعليقات فورياً\n- تسريع فائق لرفع الفيديوهات والصور',
          isForced: false,
          minVersionCode: 1,
        });
        return true;
      }

      // 1c. Direct APK Download: GET /api/app/download
      if (pathname === '/api/app/download' && method === 'GET') {
        const fs = require('fs');
        const path = require('path');
        const candidateApkPaths = [
          path.join(process.cwd(), 'downloads', 'app-release.apk'),
          path.join(process.cwd(), 'public', 'downloads', 'app-release.apk'),
          path.join(__dirname, '..', '..', 'downloads', 'app-release.apk'),
          path.join(__dirname, '..', '..', 'public', 'downloads', 'app-release.apk'),
          path.join(__dirname, '..', '..', 'build', 'web', 'downloads', 'app-release.apk'),
          path.join(__dirname, '..', '..', '3343', 'downloads', 'app-release.apk'),
          path.join(__dirname, '..', '..', '3343', 'public', 'downloads', 'app-release.apk'),
        ];
        let foundPath = null;
        for (const p of candidateApkPaths) {
          if (fs.existsSync(p)) {
            foundPath = p;
            break;
          }
        }

        if (foundPath) {
          const stat = fs.statSync(foundPath);
          res.writeHead(200, {
            'Content-Type': 'application/vnd.android.package-archive',
            'Content-Length': stat.size,
            'Content-Disposition': 'attachment; filename="Wadiq-release.apk"',
            'Access-Control-Allow-Origin': '*',
          });
          const stream = fs.createReadStream(foundPath);
          stream.pipe(res);
          return true;
        }

        // On serverless (Vercel): redirect directly to CDN static file
        res.writeHead(302, {
          'Location': `${baseUrl}/downloads/app-release.apk`,
          'Access-Control-Allow-Origin': '*',
        });
        res.end();
        return true;
      }

      // 1d. Direct IPA Download: GET /api/app/download/ipa
      if (pathname === '/api/app/download/ipa' && method === 'GET') {
        const fs = require('fs');
        const path = require('path');
        const candidateIpaPaths = [
          path.join(process.cwd(), 'downloads', 'Wadiq.ipa'),
          path.join(__dirname, '..', '..', 'downloads', 'Wadiq.ipa'),
          path.join(__dirname, '..', '..', 'build', 'ios', 'iphoneos', 'Wadiq.ipa'),
          path.join(__dirname, '..', '..', '3343', 'downloads', 'Wadiq.ipa'),
        ];
        let foundPath = null;
        for (const p of candidateIpaPaths) {
          if (fs.existsSync(p)) {
            foundPath = p;
            break;
          }
        }

        if (foundPath) {
          const stat = fs.statSync(foundPath);
          res.writeHead(200, {
            'Content-Type': 'application/octet-stream',
            'Content-Length': stat.size,
            'Content-Disposition': 'attachment; filename="Wadiq.ipa"',
            'Access-Control-Allow-Origin': '*',
          });
          const stream = fs.createReadStream(foundPath);
          stream.pipe(res);
          return true;
        }

        sendJson(res, 404, { ok: false, error: 'ملف الـ IPA غير جاهز للتحميل بعد، سيتم إتاحته قريباً.' });
        return true;
      }

      // 2. Media Upload: POST /api/media/upload (Base64 JSON legacy compatibility)
      if (pathname === '/api/media/upload' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        if (!adminManager.isFeatureEnabled('publishing')) {
          sendJson(res, 403, { ok: false, featureDisabled: true, error: 'ميزة النشر ورفع المحتوى متوقفة مؤقتاً من قبل الإدارة.' });
          return true;
        }

        const rl = checkRateLimit(`upload:${auth.sub}`, 30, 15 * 60 * 1000);
        if (!rl.allowed) {
          sendJson(res, 429, { ok: false, error: 'تم تجاوز حد رفع الملفات. حاول لاحقاً.' });
          return true;
        }

        const body = await readJsonBody(req);
        if (!body.data) {
          sendJson(res, 400, { error: 'Missing media data (Base64 string required)' });
          return true;
        }

        const base64Clean = String(body.data).replace(/^data:[^;]+;base64,/, '');
        const approxSize = Math.floor((base64Clean.length * 3) / 4);
        const check = validateUpload(body.fileName || 'upload.jpg', body.category || 'image', approxSize);
        if (!check.ok) {
          sendJson(res, 400, { ok: false, error: check.error });
          return true;
        }

        const result = await mediaManager.uploadMedia(
          body.data,
          check.cleanName,
          check.category,
          {
            ownerUsername: auth.username,
          }
        );

        sendJson(res, 200, {
          ok: true,
          ...result,
        });
        return true;
      }

      // 2b. High-Performance Direct Binary Upload: POST /api/media/upload-binary
      if (pathname === '/api/media/upload-binary' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;

        const rl = checkRateLimit(`upload:${auth.sub}`, 30, 15 * 60 * 1000);
        if (!rl.allowed) {
          sendJson(res, 429, { ok: false, error: 'تم تجاوز حد رفع الملفات. حاول لاحقاً.' });
          return true;
        }

        const rawFileName = req.headers['x-file-name'] || 'file.bin';
        const category = (req.headers['x-category'] || 'image').toLowerCase();
        let mimeType = req.headers['x-mime-type'] || req.headers['content-type'] || 'application/octet-stream';
        if (mimeType.includes(';')) mimeType = mimeType.split(';')[0].trim();

        try {
          const buffer = await readBinaryBody(req, 50 * 1024 * 1024);
          const check = validateUpload(decodeURIComponent(rawFileName), category, buffer ? buffer.length : 0);
          if (!check.ok) {
            sendJson(res, 400, { ok: false, error: check.error });
            return true;
          }

          const result = await mediaManager.uploadMedia(
            buffer,
            check.cleanName,
            check.category,
            { ownerUsername: auth.username, mimeType }
          );

          sendJson(res, 200, {
            ok: true,
            ...result,
          });
        } catch (err) {
          sendJson(res, 400, { ok: false, error: err.message });
        }
        return true;
      }

      // 3. Media Stream: GET /api/media/:fileId
      const mediaMatch = pathname.match(/^\/api\/media\/(.+?)\/?$/);
      if (mediaMatch && (method === 'GET' || method === 'HEAD')) {
        const fileId = decodeURIComponent(mediaMatch[1].trim());
        await mediaManager.streamMedia(fileId, req, res);
        return true;
      }

      // 4. Media Metadata: GET /api/media/meta/:fileId
      const metaMatch = pathname.match(/^\/api\/media\/meta\/([^/]+)$/);
      if (metaMatch && method === 'GET') {
        const fileId = metaMatch[1];
        const meta = mediaManager.getMetadata(fileId);
        if (!meta) {
          sendJson(res, 404, { error: 'Media metadata not found' });
        } else {
          sendJson(res, 200, meta);
        }
        return true;
      }

      // 5. Agora Call Session: POST /api/calls/initiate
      if (pathname === '/api/calls/initiate' && method === 'POST') {
        const body = await readJsonBody(req);
        if (!body.caller || !body.receiver) {
          sendJson(res, 400, { error: 'Missing caller or receiver username' });
          return true;
        }

        const session = agoraService.createCallSession(
          body.caller,
          body.receiver,
          Boolean(body.isVideo)
        );

        sendJson(res, 200, session);
        return true;
      }

      // 6. Community Forum Topics: POST /api/groups/create-topic
      if (pathname === '/api/groups/create-topic' && method === 'POST') {
        const body = await readJsonBody(req);
        const supergroupId = body.supergroupId || config.telegram.channels.supergroup;
        const topicName = body.name || 'New Topic';

        const result = await telegramService.createForumTopic(supergroupId, topicName);
        sendJson(res, 200, {
          ok: true,
          ...result,
        });
        return true;
      }

      // 7. Telegram Webhook: POST /api/telegram/webhook
      if (pathname === '/api/telegram/webhook' && method === 'POST') {
        const update = await readJsonBody(req);
        webhookHandler.handleUpdate(req, res, update);
        return true;
      }

      // 7b. Structured Storage Log: POST /api/storage/log-event
      if (pathname === '/api/storage/log-event' && method === 'POST') {
        const body = await readJsonBody(req);
        const channelKey = (body.channelKey || '').trim();
        const chatId = config.telegram.channels[channelKey];
        if (!chatId) {
          sendJson(res, 400, { ok: false, error: `Unknown channelKey: ${channelKey}` });
          return true;
        }
        const summary = body.summary || channelKey;
        const payloadJson = JSON.stringify({
          channelKey,
          ts: new Date().toISOString(),
          actor: body.actor || 'system',
          data: body.payload || {},
        }, null, 2);
        // Plain UTF-8 text (avoids Markdown underscore parsing errors in usernames/URLs)
        const text = `📦 [${summary}]\n👤 ${body.actor || 'system'}\n${payloadJson.slice(0, 3600)}`;
        try {
          const sent = await telegramService.callApi('sendMessage', {
            chat_id: chatId,
            text,
          });
          sendJson(res, 200, { ok: true, channelKey, chatId, messageId: sent.message_id || null });
        } catch (err) {
          sendJson(res, 500, { ok: false, error: err.message });
        }
        return true;
      }

      // 7c. Persistent User Chats & Real-Time Delivery (Supabase + Local Cache)
      if (pathname === '/api/storage/user-chats' && method === 'GET') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const convs = await chatManager.getUserConversations(auth.username);
        sendJson(res, 200, { ok: true, conversations: convs });
        return true;
      }

      if (pathname === '/api/storage/user-chats' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const body = await readJsonBody(req);
        try {
          const conv = await chatManager.saveConversation(body || {}, auth.username, auth.sub);
          sendJson(res, 200, { ok: true, conversation: conv });
        } catch (err) {
          sendJson(res, 403, { ok: false, error: err.message });
        }
        return true;
      }

      // 7d. Public Groups & Channels Discovery + Joining + Leaving
      if (pathname === '/api/storage/public-spaces' && method === 'GET') {
        const q = (parsedUrl.query.q || '').toString();
        const spaces = await chatManager.searchPublicSpaces(q);
        sendJson(res, 200, { ok: true, spaces });
        return true;
      }

      if (pathname === '/api/storage/join-chat' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const body = await readJsonBody(req);
        const convId = (body.conversationId || body.id || '').toString().trim();
        if (!convId) {
          sendJson(res, 400, { ok: false, error: 'Missing conversationId' });
          return true;
        }
        try {
          const conv = await chatManager.joinConversation(convId, body.name, auth.username, auth.sub);
          sendJson(res, 200, { ok: true, conversation: conv });
        } catch (err) {
          sendJson(res, 403, { ok: false, error: err.message });
        }
        return true;
      }

      if (pathname === '/api/storage/leave-chat' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const body = await readJsonBody(req);
        const convId = (body.conversationId || body.id || '').toString().trim();
        if (!convId) {
          sendJson(res, 400, { ok: false, error: 'Missing conversationId' });
          return true;
        }
        try {
          await chatManager.leaveConversation(convId, auth.username, auth.sub);
          sendJson(res, 200, { ok: true });
        } catch (err) {
          sendJson(res, 400, { ok: false, error: err.message });
        }
        return true;
      }

      if (pathname === '/api/storage/chat-messages' && method === 'GET') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const convId = (parsedUrl.query.conversationId || '').toString().trim();
        if (!convId) {
          sendJson(res, 400, { ok: false, error: 'Missing conversationId' });
          return true;
        }
        try {
          const msgs = await chatManager.getMessages(convId, auth.username);
          sendJson(res, 200, { ok: true, messages: msgs });
        } catch (err) {
          logSecurityEvent('unauthorized_chat_read', { actor: auth.username, convId });
          sendJson(res, 403, { ok: false, error: err.message });
        }
        return true;
      }

      if (pathname === '/api/storage/chat-messages' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        if (!adminManager.isFeatureEnabled('messaging')) {
          sendJson(res, 403, { ok: false, featureDisabled: true, error: 'ميزة المراسلات متوقفة مؤقتاً من قبل الإدارة.' });
          return true;
        }
        const body = await readJsonBody(req);
        const targetConvId = String(body?.conversation_id || body?.conversationId || '');
        if (targetConvId.startsWith('group_') && !adminManager.isFeatureEnabled('groups')) {
          sendJson(res, 403, { ok: false, featureDisabled: true, error: 'ميزة المجموعات متوقفة مؤقتاً من قبل الإدارة.' });
          return true;
        }
        if (targetConvId.startsWith('channel_') && !adminManager.isFeatureEnabled('channels')) {
          sendJson(res, 403, { ok: false, featureDisabled: true, error: 'ميزة القنوات متوقفة مؤقتاً من قبل الإدارة.' });
          return true;
        }
        try {
          const msg = await chatManager.saveMessage(body || {}, auth.username, auth.sub);
          sendJson(res, 200, { ok: true, message: msg });
        } catch (err) {
          logSecurityEvent('unauthorized_chat_post', { actor: auth.username, convId: body?.conversation_id || body?.conversationId });
          sendJson(res, 403, { ok: false, error: err.message });
        }
        return true;
      }

      if (pathname === '/api/storage/chat-messages' && method === 'DELETE') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const convId = (parsedUrl.query.conversationId || '').toString().trim();
        const msgId = (parsedUrl.query.messageId || '').toString().trim();
        try {
          await chatManager.deleteMessage(convId, msgId, auth.username);
          sendJson(res, 200, { ok: true });
        } catch (err) {
          sendJson(res, 403, { ok: false, error: err.message });
        }
        return true;
      }

      if (pathname === '/api/storage/chat-messages' && method === 'PATCH') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const body = await readJsonBody(req);
        try {
          const msg = await chatManager.editMessage(body.conversationId, body.messageId, auth.username, body.content);
          sendJson(res, 200, { ok: true, message: msg });
        } catch (err) {
          sendJson(res, 403, { ok: false, error: err.message });
        }
        return true;
      }

      if (pathname === '/api/storage/chat-read' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const body = await readJsonBody(req);
        const convId = (body.conversationId || '').toString().trim();
        if (convId) {
          await chatManager.markRead(convId, auth.username);
        }
        sendJson(res, 200, { ok: true });
        return true;
      }

      if (pathname === '/api/storage/react-message' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const body = await readJsonBody(req);
        const convId = (body.conversationId || '').toString().trim();
        const msgId = (body.messageId || '').toString().trim();
        const emoji = (body.emoji || '').toString();
        const add = body.add !== false;
        try {
          await chatManager.reactMessage(convId, msgId, emoji, add, auth.username);
          sendJson(res, 200, { ok: true });
        } catch (err) {
          sendJson(res, 403, { ok: false, error: err.message });
        }
        return true;
      }

      if (pathname === '/api/storage/chat-typing' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const body = await readJsonBody(req);
        chatManager.touchPresence(auth.username);
        chatManager.setTyping(String(body.conversationId || ''), auth.username, body.isTyping !== false);
        sendJson(res, 200, { ok: true });
        return true;
      }

      if (pathname === '/api/storage/chat-typing' && method === 'GET') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        chatManager.touchPresence(auth.username);
        const convId = (parsedUrl.query.conversationId || '').toString();
        const peer = (parsedUrl.query.peer || '').toString();
        const typingUsers = chatManager.getTypingUsers(convId, auth.username);
        const peerPresence = peer ? chatManager.getPresence(peer) : null;
        sendJson(res, 200, { ok: true, typingUsers, peerPresence });
        return true;
      }

      if (pathname === '/api/storage/pin-message' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const body = await readJsonBody(req);
        try {
          await chatManager.pinMessage(String(body.conversationId || ''), body.messageId, body.messageText, auth.username);
          sendJson(res, 200, { ok: true });
        } catch (err) {
          sendJson(res, 403, { ok: false, error: err.message });
        }
        return true;
      }

      if (pathname === '/api/storage/view-message' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const body = await readJsonBody(req);
        const count = chatManager.incrementView(String(body.conversationId || ''), String(body.messageId || ''), auth.username);
        sendJson(res, 200, { ok: true, viewsCount: count });
        return true;
      }

      // 8. Auth: POST /api/auth/register
      if (pathname === '/api/auth/register' && method === 'POST') {
        const rl = checkRateLimit(`register:${clientIp}`, 5, 15 * 60 * 1000);
        if (!rl.allowed) {
          logSecurityEvent('rate_limit_register', { ip: clientIp });
          sendJson(res, 429, { ok: false, error: 'محاولات تسجيل كثيرة جداً. يرجى الانتظار قليلاً.' });
          return true;
        }
        const body = await readJsonBody(req);
        try {
          const result = await authManager.register({
            ...body,
            userAgent,
            ipAddress: clientIp,
          });
          logSecurityEvent('user_registered', { username: result.user.username, ip: clientIp });
          sendJson(res, 200, { ok: true, ...result });
        } catch (err) {
          sendJson(res, 400, { ok: false, error: err.message });
        }
        return true;
      }

      // 8b. Auth: POST /api/auth/oauth-sync
      if (pathname === '/api/auth/oauth-sync' && method === 'POST') {
        const body = await readJsonBody(req);
        try {
          const result = await authManager.oauthSync({
            ...body,
            userAgent,
            ipAddress: clientIp,
          });
          logSecurityEvent('oauth_sync_success', { username: result.user.username, ip: clientIp });
          sendJson(res, 200, { ok: true, ...result });
        } catch (err) {
          sendJson(res, 400, { ok: false, error: err.message });
        }
        return true;
      }

      // 9. Auth: POST /api/auth/login
      if (pathname === '/api/auth/login' && method === 'POST') {
        const rl = checkRateLimit(`login:${clientIp}`, 10, 15 * 60 * 1000);
        if (!rl.allowed) {
          logSecurityEvent('rate_limit_login', { ip: clientIp });
          sendJson(res, 429, { ok: false, error: 'تم تجاوز عدد محاولات تسجيل الدخول. حاول بعد 15 دقيقة.' });
          return true;
        }
        const body = await readJsonBody(req);
        const blocked = adminManager.isUserBlocked(body.usernameOrEmail);
        if (blocked) {
          sendJson(res, 403, { ok: false, error: blocked.status === 'banned' ? 'تم حظر هذا الحساب من قبل الإدارة.' : 'تم إيقاف هذا الحساب مؤقتاً.' });
          return true;
        }
        try {
          const result = await authManager.login(
            body.usernameOrEmail,
            body.password,
            userAgent,
            clientIp
          );
          logSecurityEvent('login_success', { username: result.user.username, ip: clientIp });
          sendJson(res, 200, { ok: true, ...result });
        } catch (err) {
          logSecurityEvent('login_failed', { target: String(body.usernameOrEmail || ''), ip: clientIp });
          sendJson(res, 401, { ok: false, error: err.message });
        }
        return true;
      }

      // 10. Auth: POST /api/auth/refresh
      if (pathname === '/api/auth/refresh' && method === 'POST') {
        const rl = checkRateLimit(`refresh:${clientIp}`, 30, 15 * 60 * 1000);
        if (!rl.allowed) {
          sendJson(res, 429, { ok: false, error: 'طلبات تحديث الجلسة كثيرة جداً.' });
          return true;
        }
        const body = await readJsonBody(req);
        if (!body.refreshToken) {
          sendJson(res, 400, { ok: false, error: 'رمز التجديد مطلوب.' });
          return true;
        }

        const session = await tokenManager.refreshSession(body.refreshToken, userAgent, clientIp);
        if (!session) {
          sendJson(res, 401, { ok: false, error: 'انتهت صلاحية الجلسة أو تم إلغاؤها. يرجى تسجيل الدخول مجدداً.' });
          return true;
        }

        sendJson(res, 200, { ok: true, tokens: session });
        return true;
      }

      // 11. Auth: POST /api/auth/logout (Instant Revocation)
      if (pathname === '/api/auth/logout' && method === 'POST') {
        const auth = await getVerifiedAuth(req);
        if (auth && auth.sid) {
          await tokenManager.revokeSession(auth.sid);
          logSecurityEvent('logout', { userId: auth.sub, sid: auth.sid });
        }
        sendJson(res, 200, { ok: true, message: 'تم تسجيل الخروج بنجاح.' });
        return true;
      }

      // 11b. Sessions: GET /api/auth/sessions
      if (pathname === '/api/auth/sessions' && method === 'GET') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const sessions = await tokenManager.listUserSessions(auth.sub);
        sendJson(res, 200, {
          ok: true,
          currentSessionId: auth.sid || null,
          sessions: sessions.map(s => ({
            id: s.id,
            userAgent: s.user_agent || 'جهاز غير معروف',
            ipAddress: s.ip_address || '',
            createdAt: s.created_at,
            expiresAt: s.expires_at,
            isCurrent: s.id === auth.sid,
          })),
        });
        return true;
      }

      // 11c. Sessions: POST /api/auth/sessions/revoke-others
      if (pathname === '/api/auth/sessions/revoke-others' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const count = await tokenManager.revokeOtherUserSessions(auth.sub, auth.sid);
        logSecurityEvent('revoke_other_sessions', { userId: auth.sub, count });
        sendJson(res, 200, { ok: true, revokedCount: count, message: 'تم إنهاء جميع الجلسات الأخرى.' });
        return true;
      }

      // 11d. Sessions: DELETE /api/auth/sessions/:sessionId
      const deleteSessionMatch = pathname.match(/^\/api\/auth\/sessions\/([^/]+)$/);
      if (deleteSessionMatch && method === 'DELETE') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const targetSid = deleteSessionMatch[1];
        const ok = await tokenManager.revokeSessionForUser(auth.sub, targetSid);
        if (!ok) {
          sendJson(res, 404, { ok: false, error: 'الجلسة غير موجودة أو غير مصرح بها.' });
          return true;
        }
        logSecurityEvent('revoke_session', { userId: auth.sub, targetSid });
        sendJson(res, 200, { ok: true, message: 'تم إنهاء الجلسة بنجاح.' });
        return true;
      }

      // 12. Auth: GET /api/auth/me (Protected Profile)
      if (pathname === '/api/auth/me' && method === 'GET') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;

        const profiles = await supabaseAdmin.select('profiles', `id=eq.${auth.sub}`);
        const creds = await supabaseAdmin.select('auth_credentials', `id=eq.${auth.sub}&select=email`);
        const p = profiles && profiles.length > 0 ? profiles[0] : null;

        if (!p) {
          sendJson(res, 404, { ok: false, error: 'الملف الشخصي غير موجود.' });
          return true;
        }

        sendJson(res, 200, {
          ok: true,
          user: {
            id: p.id,
            username: p.username,
            fullName: p.full_name,
            email: creds && creds.length > 0 ? creds[0].email : '',
            role: p.role,
            bio: p.bio,
            avatarUrl: p.avatar_url,
            department: p.department,
            academicStage: p.academic_stage,
            followersCount: p.followers_count,
            followingCount: p.following_count,
          }
        });
        return true;
      }

      // 13. Auth: POST /api/auth/change-password
      if (pathname === '/api/auth/change-password' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;

        const body = await readJsonBody(req);
        try {
          await authManager.changePassword(auth.sub, body.currentPassword, body.newPassword);
          logSecurityEvent('password_changed', { userId: auth.sub, ip: clientIp });
          sendJson(res, 200, { ok: true, message: 'تم تحديث كلمة المرور وإلغاء الجلسات الأخرى بنجاح.' });
        } catch (err) {
          sendJson(res, 400, { ok: false, error: err.message });
        }
        return true;
      }

      // 13b. Auth: POST /api/auth/avatar (Update User Profile Picture Asynchronously)
      if (pathname === '/api/auth/avatar' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;

        const body = await readJsonBody(req);
        if (!body.avatarUrl) {
          sendJson(res, 400, { ok: false, error: 'رابط الصورة مطلوب.' });
          return true;
        }

        try {
          const result = await authManager.updateAvatar(auth.sub, body.avatarUrl);
          sendJson(res, 200, { ok: true, ...result });
        } catch (err) {
          sendJson(res, 400, { ok: false, error: err.message });
        }
        return true;
      }

      // 14. Auth Check User Exists: GET /api/auth/check-user?u=...
      if (pathname === '/api/auth/check-user' && method === 'GET') {
        const queryUser = (parsedUrl.query.u || '').toString();
        const user = await authManager.findUser(queryUser);
        sendJson(res, 200, { exists: Boolean(user), user: user ? { username: user.username } : null });
        return true;
      }

      // 14b. Search Users: GET /api/auth/search-users?q=...
      if (pathname === '/api/auth/search-users' && method === 'GET') {
        const q = (parsedUrl.query.q || '').toString();
        const users = await authManager.searchUsers(q);
        sendJson(res, 200, { ok: true, users });
        return true;
      }

      // 14c. Posts Feed: GET /api/posts & Create Post: POST /api/posts (bypasses client RLS via supabaseAdmin)
      if (pathname === '/api/posts' && method === 'GET') {
        try {
          const rows = await supabaseAdmin.select('posts', 'select=*&order=created_at.desc&limit=100');
          const profiles = await supabaseAdmin.select('profiles', 'select=username,avatar_url,full_name').catch(() => []);
          const profMap = {};
          if (Array.isArray(profiles)) {
            for (const p of profiles) {
              const u = (p.username || '').toString().toLowerCase();
              if (u) profMap[u] = p;
            }
          }
          const enriched = Array.isArray(rows)
            ? rows.map((r) => {
                const u = (r.author_username || '').toString().toLowerCase();
                const prof = profMap[u];
                if (prof && (!r.author_avatar || r.author_avatar === '')) {
                  r.author_avatar = prof.avatar_url || '';
                }
                return r;
              })
            : [];
          sendJson(res, 200, { ok: true, posts: enriched });
        } catch (err) {
          sendJson(res, 500, { ok: false, error: err.message });
        }
        return true;
      }

      if (pathname === '/api/posts' && method === 'POST') {
        const auth = requireAuth(req, res);
        if (!auth) return true;
        const body = await readJsonBody(req);
        try {
          const profiles = await supabaseAdmin.select('profiles', `username=eq.${encodeURIComponent(auth.username)}&select=*`).catch(() => []);
          const prof = Array.isArray(profiles) && profiles.length > 0 ? profiles[0] : null;
          const now = new Date();
          const expires = new Date(now.getTime() + 10 * 24 * 60 * 60 * 1000);
          const payload = {
            author_name: prof?.full_name || body.author_name || auth.username,
            author_username: auth.username,
            author_avatar: prof?.avatar_url || body.author_avatar || '',
            content: (body.content || '').toString(),
            media_urls: Array.isArray(body.media_urls) ? body.media_urls : [],
            poll_question: body.poll_question || null,
            poll_options: Array.isArray(body.poll_options) ? body.poll_options : [],
            created_at: now.toISOString(),
            expires_at: expires.toISOString(),
          };
          if (auth.sub && /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$/.test(auth.sub)) {
            payload.author_id = auth.sub;
          }
          const inserted = await supabaseAdmin.insert('posts', payload);
          sendJson(res, 200, { ok: true, post: Array.isArray(inserted) ? inserted[0] : inserted });
        } catch (err) {
          sendJson(res, 400, { ok: false, error: err.message });
        }
        return true;
      }

      // 14d. Wadiq Recommendation Engine Endpoints
      if (pathname === '/api/recommendations/posts' && method === 'POST') {
        const body = await readJsonBody(req);
        const engine = await recBridge.syncFromSupabaseIfNeeded();
        const viewerId = String(body.viewerId || '').replace(/^@/, '').trim().toLowerCase();
        if (viewerId && !engine.store.getUser(viewerId)) {
          engine.upsertUser({ id: viewerId, username: viewerId, fullName: viewerId });
        }
        const feed = engine.getPostsFeed({
          viewerId: viewerId || null,
          limit: Number(body.limit || 40),
          offset: Number(body.offset || 0),
          seenIds: Array.isArray(body.seenIds) ? body.seenIds : [],
        });
        sendJson(res, 200, { ok: true, ...feed });
        return true;
      }

      if (pathname === '/api/recommendations/reels' && method === 'POST') {
        const body = await readJsonBody(req);
        const engine = await recBridge.syncFromSupabaseIfNeeded();
        const viewerId = String(body.viewerId || '').replace(/^@/, '').trim().toLowerCase();
        if (viewerId && !engine.store.getUser(viewerId)) {
          engine.upsertUser({ id: viewerId, username: viewerId, fullName: viewerId });
        }
        const feed = engine.getReelsFeed({
          viewerId: viewerId || null,
          limit: Number(body.limit || 30),
          offset: Number(body.offset || 0),
          seenIds: Array.isArray(body.seenIds) ? body.seenIds : [],
        });
        sendJson(res, 200, { ok: true, ...feed });
        return true;
      }

      if (pathname === '/api/recommendations/accounts' && method === 'POST') {
        const body = await readJsonBody(req);
        const engine = await recBridge.syncFromSupabaseIfNeeded();
        const viewerId = String(body.viewerId || '').replace(/^@/, '').trim().toLowerCase();
        const suggestions = engine.getAccountSuggestions({
          viewerId,
          limit: Number(body.limit || 10),
        });
        sendJson(res, 200, { ok: true, suggestions });
        return true;
      }

      if (pathname === '/api/recommendations/trending' && method === 'GET') {
        const engine = await recBridge.syncFromSupabaseIfNeeded();
        const viewerId = (parsedUrl.query.viewerId || '').toString().replace(/^@/, '').trim().toLowerCase() || null;
        const limit = Number(parsedUrl.query.limit || 10);
        const trending = engine.getTrending({ viewerId, limit });
        sendJson(res, 200, { ok: true, ...trending });
        return true;
      }

      if (pathname === '/api/recommendations/signal' && method === 'POST') {
        const body = await readJsonBody(req);
        const engine = await recBridge.getEngine();
        const userId = String(body.userId || '').replace(/^@/, '').trim().toLowerCase();
        if (userId) {
          if (!engine.store.getUser(userId)) {
            engine.upsertUser({ id: userId, username: userId, fullName: userId });
          }
          const ev = engine.recordSignal({ ...body, userId });
          sendJson(res, 200, { ok: true, event: ev });
        } else {
          sendJson(res, 400, { ok: false, error: 'userId required' });
        }
        return true;
      }

      // 15. Post Comments: GET /api/posts/:postId/comments
      const commentsGetMatch = pathname.match(/^\/api\/posts\/([^/]+)\/comments$/);
      if (commentsGetMatch && method === 'GET') {
        const postId = commentsGetMatch[1];
        const comments = await socialManager.getComments(postId);
        sendJson(res, 200, { ok: true, comments });
        return true;
      }

      // 16. Post Comments: POST /api/posts/:postId/comments
      const commentsPostMatch = pathname.match(/^\/api\/posts\/([^/]+)\/comments$/);
      if (commentsPostMatch && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        if (!adminManager.isFeatureEnabled('posts')) {
          sendJson(res, 403, { ok: false, featureDisabled: true, error: 'ميزة المنشورات متوقفة مؤقتاً من قبل الإدارة.' });
          return true;
        }
        const postId = commentsPostMatch[1];
        const body = await readJsonBody(req);

        const commentData = {
          ...body,
          userId: auth.sub,
          username: auth.username,
          author_name: body.author || auth.username,
        };

        const comment = await socialManager.addComment(postId, commentData);
        sendJson(res, 200, { ok: true, comment });
        return true;
      }

      // 16b. Post Like / React: POST /api/posts/:postId/react
      const reactPostMatch = pathname.match(/^\/api\/posts\/([^/]+)\/react$/);
      if (reactPostMatch && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const postId = reactPostMatch[1];
        const body = await readJsonBody(req);
        const reactionType = body.reaction || 'like';

        const result = await socialManager.toggleLikePost(postId, auth.username, reactionType);
        sendJson(res, 200, result);
        return true;
      }

      // 16c. Post Repost: POST /api/posts/:postId/repost
      const repostPostMatch = pathname.match(/^\/api\/posts\/([^/]+)\/repost$/);
      if (repostPostMatch && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const postId = repostPostMatch[1];

        const result = await socialManager.toggleRepostPost(postId, auth.username);
        sendJson(res, 200, result);
        return true;
      }

      // 16d. Comment Vote: POST /api/comments/:commentId/vote
      const commentVoteMatch = pathname.match(/^\/api\/comments\/([^/]+)\/vote$/);
      if (commentVoteMatch && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const commentId = commentVoteMatch[1];
        const body = await readJsonBody(req);
        const voteType = body.voteType || 'like';

        const result = await socialManager.voteComment(commentId, voteType);
        sendJson(res, 200, result);
        return true;
      }

      // 17. Notifications: GET /api/notifications
      if (pathname === '/api/notifications' && method === 'GET') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;

        const notifications = await socialManager.getNotifications(auth.username);
        sendJson(res, 200, { ok: true, notifications });
        return true;
      }

      // Backward compatible: GET /api/notifications/:username (requires strict auth matching)
      const notifsGetMatch = pathname.match(/^\/api\/notifications\/([^/]+)$/);
      if (notifsGetMatch && method === 'GET') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const username = decodeURIComponent(notifsGetMatch[1]);
        if (auth.username.toLowerCase() !== username.toLowerCase()) {
          logSecurityEvent('unauthorized_notifications_read', { actor: auth.username, target: username });
          sendJson(res, 403, { ok: false, error: 'ممنوع الوصول لإشعارات مستخدم آخر.' });
          return true;
        }

        const notifications = await socialManager.getNotifications(auth.username);
        sendJson(res, 200, { ok: true, notifications });
        return true;
      }

      // 18. Notifications: POST /api/notifications/read-all
      if (pathname === '/api/notifications/read-all' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;

        await socialManager.markAllAsRead(auth.username);
        sendJson(res, 200, { ok: true, message: 'تم تعليم جميع الإشعارات كمقروءة.' });
        return true;
      }

      // 18b. Notifications: POST /api/notifications/:id/read
      const notifReadMatch = pathname.match(/^\/api\/notifications\/([^/]+)\/read$/);
      if (notifReadMatch && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const ok = await socialManager.markNotificationRead(auth.username, notifReadMatch[1]);
        sendJson(res, ok ? 200 : 404, { ok });
        return true;
      }

      // 18c. Notifications: DELETE /api/notifications/:id
      const notifDeleteMatch = pathname.match(/^\/api\/notifications\/([^/]+)$/);
      if (notifDeleteMatch && method === 'DELETE') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const ok = await socialManager.deleteNotification(auth.username, notifDeleteMatch[1]);
        sendJson(res, ok ? 200 : 404, { ok });
        return true;
      }

      // 19. Notifications: POST /api/notifications (Create notification)
      if (pathname === '/api/notifications' && method === 'POST') {
        const auth = await requireAuth(req, res, sendJson);
        if (!auth) return true;
        const body = await readJsonBody(req);

        const notif = await socialManager.addNotification(body.targetUsername, {
          ...body,
          senderUsername: auth.username,
        });
        sendJson(res, 200, { ok: true, notification: notif });
        return true;
      }

      // 20. Reports: POST /api/reports
      if (pathname === '/api/reports' && method === 'POST') {
        const auth = await getVerifiedAuth(req);
        const body = await readJsonBody(req);
        const targetType = String(body.targetType || '').trim();
        const targetId = String(body.targetId || '').trim();
        const reason = String(body.reason || '').trim();
        if (!targetType || !targetId || !reason) {
          sendJson(res, 400, { ok: false, error: 'بيانات البلاغ غير مكتملة.' });
          return true;
        }
        const report = await adminManager.addReport({
          targetType,
          targetId,
          reason,
          assignedTeam: body.assignedTeam || 'Team Ashura',
          reporter: auth ? auth.username : (body.reporter || 'guest'),
        });
        sendJson(res, 200, { ok: true, report });
        return true;
      }

      // Route not handled
      sendJson(res, 404, { error: `Endpoint not found: ${pathname}` });
      return true;
    } catch (err) {
      console.error(`[ApiRouter] Error handling ${method} ${pathname}:`, err);
      const responsePayload = { ok: false, error: 'Internal server error' };
      if (config.nodeEnv !== 'production') {
        responsePayload.details = err.message;
      }
      sendJson(res, 500, responsePayload);
      return true;
    }
  }
}

module.exports = new ApiRouter();
