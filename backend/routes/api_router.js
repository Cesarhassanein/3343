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
const supabaseAdmin = require('../database/supabase_admin');
const config = require('../config');

// Persistent chat & message backup store (survives logout/login across sessions)
const CHAT_STORE_PATH = path.join(config.cache.dir, 'wadiq_chats_backup.json');
const _chatStore = { conversations: {}, messages: {} };
try {
  if (fs.existsSync(CHAT_STORE_PATH)) {
    const raw = JSON.parse(fs.readFileSync(CHAT_STORE_PATH, 'utf8'));
    if (raw && typeof raw === 'object') {
      _chatStore.conversations = raw.conversations || {};
      _chatStore.messages = raw.messages || {};
    }
  }
} catch (_) {}

function _saveChatStore() {
  try {
    fs.mkdirSync(path.dirname(CHAT_STORE_PATH), { recursive: true });
    fs.writeFileSync(CHAT_STORE_PATH, JSON.stringify(_chatStore));
  } catch (_) {}
}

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

function sendJson(res, statusCode, data) {
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=UTF-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization, Range',
  });
  res.end(JSON.stringify(data));
}

function getAuthUser(req) {
  const authHeader = req.headers['authorization'] || '';
  if (!authHeader.startsWith('Bearer ')) return null;
  const token = authHeader.substring(7).trim();
  return tokenManager.verifyAccessToken(token);
}

class ApiRouter {
  async handle(req, res) {
    const parsedUrl = url.parse(req.url, true);
    const pathname = parsedUrl.pathname;
    const method = req.method.toUpperCase();

    // CORS preflight
    if (method === 'OPTIONS') {
      res.writeHead(204, {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type, Authorization, Range',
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
        const body = await readJsonBody(req);
        if (!body.data) {
          sendJson(res, 400, { error: 'Missing media data (Base64 string required)' });
          return true;
        }

        const auth = getAuthUser(req);
        const owner = auth ? auth.username : (body.ownerUsername || 'anon');

        const result = await mediaManager.uploadMedia(
          body.data,
          body.fileName || 'upload.jpg',
          body.category || 'image',
          {
            ownerUsername: owner,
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
        const rawFileName = req.headers['x-file-name'] || 'file.bin';
        const sanitizedFileName = path.basename(decodeURIComponent(rawFileName)).replace(/[^a-zA-Z0-9._-]/g, '_');
        const ext = path.extname(sanitizedFileName).toLowerCase();

        // Security check: Block dangerous executable extensions
        const blockedExtensions = ['.exe', '.sh', '.bat', '.cmd', '.msi', '.php', '.pl', '.py', '.js', '.vbs', '.apk', '.jar', '.dll'];
        if (blockedExtensions.includes(ext)) {
          sendJson(res, 400, { ok: false, error: 'نوع الملف غير مسموح به لأسباب أمنية.' });
          return true;
        }

        const category = (req.headers['x-category'] || 'image').toLowerCase();
        let mimeType = req.headers['x-mime-type'] || req.headers['content-type'] || 'application/octet-stream';
        if (mimeType.includes(';')) mimeType = mimeType.split(';')[0].trim();

        const allowedCategories = ['image', 'avatar', 'reel', 'video', 'voice', 'audio', 'document'];
        if (!allowedCategories.includes(category)) {
          sendJson(res, 400, { ok: false, error: 'فئة الوسائط غير صالحة.' });
          return true;
        }

        const auth = getAuthUser(req);
        const owner = auth ? auth.username : (req.headers['x-owner-username'] || 'anon');

        try {
          const buffer = await readBinaryBody(req, 50 * 1024 * 1024);
          if (!buffer || buffer.length === 0) {
            sendJson(res, 400, { ok: false, error: 'الملف المرسل فارغ.' });
            return true;
          }

          const result = await mediaManager.uploadMedia(
            buffer,
            sanitizedFileName,
            category,
            { ownerUsername: owner, mimeType }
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

      // 7c. Persistent User Chats & Real-Time Delivery Backup (1-to-1, Groups, Channels)
      if (pathname === '/api/storage/user-chats' && method === 'GET') {
        const uname = (parsedUrl.query.username || '').toString().replace(/^@/, '').trim().toLowerCase();
        const convs = Object.values(_chatStore.conversations).filter((c) => {
          if (!uname) return true;
          const id = (c.id || '').toLowerCase();
          const owner = (c.owner_username || '').toLowerCase();
          const target = (c.username || '').toLowerCase();
          const members = Array.isArray(c.member_usernames) ? c.member_usernames.map(m => String(m).toLowerCase()) : [];
          // Match exact direct chat participants (direct_u1_u2)
          let isDirectParticipant = false;
          if (id.startsWith('direct_')) {
            const parts = id.substring('direct_'.length).split('_');
            if (parts.includes(uname)) isDirectParticipant = true;
          }
          return c.is_channel || isDirectParticipant || owner === uname || target === uname || members.includes(uname);
        });
        convs.sort((a, b) => String(b.updated_at || '').localeCompare(String(a.updated_at || '')));
        sendJson(res, 200, { ok: true, conversations: convs });
        return true;
      }

      if (pathname === '/api/storage/user-chats' && method === 'POST') {
        const body = await readJsonBody(req);
        if (body && body.id) {
          const prev = _chatStore.conversations[body.id] || {};
          const prevMembers = Array.isArray(prev.member_usernames) ? prev.member_usernames.map(m => String(m).toLowerCase()) : [];
          const newMembers = Array.isArray(body.member_usernames) ? body.member_usernames.map(m => String(m).toLowerCase()) : [];
          const mergedMembers = Array.from(new Set([...prevMembers, ...newMembers].filter(Boolean)));
          _chatStore.conversations[body.id] = {
            ...prev,
            ...body,
            member_usernames: mergedMembers.length > 0 ? mergedMembers : (body.member_usernames || prev.member_usernames || []),
            updated_at: new Date().toISOString(),
          };
          _saveChatStore();
        }
        sendJson(res, 200, { ok: true, conversation: body && body.id ? _chatStore.conversations[body.id] : null });
        return true;
      }

      // 7d. Public Groups & Channels Discovery + Joining
      if (pathname === '/api/storage/public-spaces' && method === 'GET') {
        const q = (parsedUrl.query.q || '').toString().replace(/^@/, '').trim().toLowerCase();
        const spaces = Object.values(_chatStore.conversations).filter((c) => {
          if (!c.is_channel && !c.is_group) return false;
          if (!q) return true;
          const name = String(c.name || '').toLowerCase();
          const uname = String(c.username || '').toLowerCase();
          const desc = String(c.description || '').toLowerCase();
          return name.includes(q) || uname.includes(q) || desc.includes(q);
        });
        spaces.sort((a, b) => String(b.updated_at || '').localeCompare(String(a.updated_at || '')));
        sendJson(res, 200, { ok: true, spaces });
        return true;
      }

      if (pathname === '/api/storage/join-chat' && method === 'POST') {
        const body = await readJsonBody(req);
        const convId = (body.conversationId || body.id || '').toString().trim();
        const uname = (body.username || '').toString().replace(/^@/, '').trim().toLowerCase();
        if (!convId || !uname) {
          sendJson(res, 400, { ok: false, error: 'Missing conversationId or username' });
          return true;
        }
        let conv = _chatStore.conversations[convId];
        if (!conv) {
          const isChan = convId.startsWith('channel_');
          const isGrp = convId.startsWith('group_');
          conv = {
            id: convId,
            name: body.name || convId.replace(/^(channel_|group_)/, ''),
            username: convId.replace(/^(channel_|group_)/, ''),
            is_channel: isChan,
            is_group: isGrp,
            member_usernames: [],
            admin_usernames: [],
            banned_usernames: [],
            restricted_usernames: [],
          };
        }
        const members = Array.isArray(conv.member_usernames) ? conv.member_usernames.map(m => String(m).toLowerCase()) : [];
        if (!members.includes(uname)) members.push(uname);
        conv.member_usernames = members;
        conv.updated_at = new Date().toISOString();
        _chatStore.conversations[convId] = conv;
        _saveChatStore();
        sendJson(res, 200, { ok: true, conversation: conv });
        return true;
      }

      if (pathname === '/api/storage/chat-messages' && method === 'GET') {
        const convId = (parsedUrl.query.conversationId || '').toString().trim();
        const msgs = convId ? (_chatStore.messages[convId] || []) : [];
        msgs.sort((a, b) => String(a.created_at || '').localeCompare(String(b.created_at || '')));
        sendJson(res, 200, { ok: true, messages: msgs });
        return true;
      }

      if (pathname === '/api/storage/chat-messages' && method === 'POST') {
        const body = await readJsonBody(req);
        const convId = (body.conversation_id || body.conversationId || '').toString().trim();
        if (convId) {
          if (!_chatStore.messages[convId]) _chatStore.messages[convId] = [];
          const list = _chatStore.messages[convId];
          const existingIdx = list.findIndex(m => m.id === body.id);
          if (existingIdx !== -1) {
            list[existingIdx] = { ...list[existingIdx], ...body };
          } else {
            list.push(body);
          }
          list.sort((a, b) => String(a.created_at || '').localeCompare(String(b.created_at || '')));

          // Auto-ensure conversation entry exists and updates for BOTH sender and recipient
          const sender = String(body.sender_username || '').replace(/^@/, '').trim().toLowerCase();
          const recipient = String(body.recipient_username || '').replace(/^@/, '').trim().toLowerCase();
          const existingConv = _chatStore.conversations[convId] || {
            id: convId,
            name: convId.startsWith('channel_')
              ? convId.replace('channel_', '')
              : convId.startsWith('group_')
                  ? convId.replace('group_', '')
                  : (recipient || sender || convId),
            username: recipient || convId.replace(/^(channel_|group_|direct_)/, ''),
            is_channel: convId.startsWith('channel_'),
            is_group: convId.startsWith('group_'),
            owner_username: sender,
            member_usernames: [],
          };
          const memberSet = new Set(
            (Array.isArray(existingConv.member_usernames) ? existingConv.member_usernames : []).map(m => String(m).toLowerCase())
          );
          if (sender) memberSet.add(sender);
          if (recipient && !existingConv.is_channel && !existingConv.is_group) memberSet.add(recipient);
          const previewText = body.is_voice
            ? `🎤 تسجيل صوتي (${body.voice_duration || '0:01'})`
            : (String(body.content || '').trim() || (body.media_type === 'image' ? '📷 صورة' : 'مرفق'));
          existingConv.last_message = previewText;
          existingConv.time = body.time || existingConv.time || 'الآن';
          existingConv.member_usernames = Array.from(memberSet);
          existingConv.updated_at = new Date().toISOString();
          _chatStore.conversations[convId] = existingConv;

          _saveChatStore();
        }
        sendJson(res, 200, { ok: true });
        return true;
      }

      if (pathname === '/api/storage/react-message' && method === 'POST') {
        const body = await readJsonBody(req);
        const convId = (body.conversationId || '').toString().trim();
        const msgId = (body.messageId || '').toString().trim();
        const emoji = (body.emoji || '').toString();
        const add = body.add !== false;
        if (convId && msgId && Array.isArray(_chatStore.messages[convId])) {
          const msg = _chatStore.messages[convId].find(m => m.id === msgId);
          if (msg) {
            const list = Array.isArray(msg.reactions) ? [...msg.reactions] : [];
            if (add) list.push(emoji);
            else {
              const i = list.indexOf(emoji);
              if (i !== -1) list.splice(i, 1);
            }
            msg.reactions = list;
            _saveChatStore();
          }
        }
        sendJson(res, 200, { ok: true });
        return true;
      }

      // 8. Auth: POST /api/auth/register
      if (pathname === '/api/auth/register' && method === 'POST') {
        const body = await readJsonBody(req);
        try {
          const result = await authManager.register({
            ...body,
            userAgent,
            ipAddress: clientIp,
          });
          sendJson(res, 200, { ok: true, ...result });
        } catch (err) {
          sendJson(res, 400, { ok: false, error: err.message });
        }
        return true;
      }

      // 9. Auth: POST /api/auth/login
      if (pathname === '/api/auth/login' && method === 'POST') {
        const body = await readJsonBody(req);
        try {
          const result = await authManager.login(
            body.usernameOrEmail,
            body.password,
            userAgent,
            clientIp
          );
          sendJson(res, 200, { ok: true, ...result });
        } catch (err) {
          sendJson(res, 401, { ok: false, error: err.message });
        }
        return true;
      }

      // 10. Auth: POST /api/auth/refresh
      if (pathname === '/api/auth/refresh' && method === 'POST') {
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
        const auth = getAuthUser(req);
        if (auth && auth.sid) {
          await tokenManager.revokeSession(auth.sid);
        }
        sendJson(res, 200, { ok: true, message: 'تم تسجيل الخروج بنجاح.' });
        return true;
      }

      // 12. Auth: GET /api/auth/me (Protected Profile)
      if (pathname === '/api/auth/me' && method === 'GET') {
        const auth = getAuthUser(req);
        if (!auth) {
          sendJson(res, 401, { ok: false, error: 'غير مصرح.' });
          return true;
        }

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
        const auth = getAuthUser(req);
        if (!auth) {
          sendJson(res, 401, { ok: false, error: 'غير مصرح.' });
          return true;
        }

        const body = await readJsonBody(req);
        try {
          await authManager.changePassword(auth.sub, body.currentPassword, body.newPassword);
          sendJson(res, 200, { ok: true, message: 'تم تحديث كلمة المرور وإلغاء الجلسات الأخرى بنجاح.' });
        } catch (err) {
          sendJson(res, 400, { ok: false, error: err.message });
        }
        return true;
      }

      // 13b. Auth: POST /api/auth/avatar (Update User Profile Picture Asynchronously)
      if (pathname === '/api/auth/avatar' && method === 'POST') {
        const auth = getAuthUser(req);
        if (!auth) {
          sendJson(res, 401, { ok: false, error: 'غير مصرح.' });
          return true;
        }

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
        const postId = commentsPostMatch[1];
        const body = await readJsonBody(req);
        const auth = getAuthUser(req);

        const commentData = {
          ...body,
          userId: auth ? auth.sub : null,
          username: auth ? auth.username : (body.username || 'user'),
          author_name: auth ? (body.author || auth.username) : body.author,
        };

        const comment = await socialManager.addComment(postId, commentData);
        sendJson(res, 200, { ok: true, comment });
        return true;
      }

      // 16b. Post Like / React: POST /api/posts/:postId/react
      const reactPostMatch = pathname.match(/^\/api\/posts\/([^/]+)\/react$/);
      if (reactPostMatch && method === 'POST') {
        const postId = reactPostMatch[1];
        const body = await readJsonBody(req);
        const auth = getAuthUser(req);
        const username = auth ? auth.username : (body.username || 'user');
        const reactionType = body.reaction || 'like';

        const result = await socialManager.toggleLikePost(postId, username, reactionType);
        sendJson(res, 200, result);
        return true;
      }

      // 16c. Post Repost: POST /api/posts/:postId/repost
      const repostPostMatch = pathname.match(/^\/api\/posts\/([^/]+)\/repost$/);
      if (repostPostMatch && method === 'POST') {
        const postId = repostPostMatch[1];
        const body = await readJsonBody(req);
        const auth = getAuthUser(req);
        const username = auth ? auth.username : (body.username || 'user');

        const result = await socialManager.toggleRepostPost(postId, username);
        sendJson(res, 200, result);
        return true;
      }

      // 16d. Comment Vote: POST /api/comments/:commentId/vote
      const commentVoteMatch = pathname.match(/^\/api\/comments\/([^/]+)\/vote$/);
      if (commentVoteMatch && method === 'POST') {
        const commentId = commentVoteMatch[1];
        const body = await readJsonBody(req);
        const voteType = body.voteType || 'like';

        const result = await socialManager.voteComment(commentId, voteType);
        sendJson(res, 200, result);
        return true;
      }

      // 17. Notifications: GET /api/notifications
      if (pathname === '/api/notifications' && method === 'GET') {
        const auth = getAuthUser(req);
        if (!auth) {
          sendJson(res, 401, { ok: false, error: 'غير مصرح.' });
          return true;
        }

        const notifications = await socialManager.getNotifications(auth.username);
        sendJson(res, 200, { ok: true, notifications });
        return true;
      }

      // Backward compatible: GET /api/notifications/:username (requires auth matching)
      const notifsGetMatch = pathname.match(/^\/api\/notifications\/([^/]+)$/);
      if (notifsGetMatch && method === 'GET') {
        const username = notifsGetMatch[1];
        const auth = getAuthUser(req);
        // Ensure user can only read their own notifications
        if (auth && auth.username.toLowerCase() !== username.toLowerCase()) {
          sendJson(res, 403, { ok: false, error: 'ممنوع الوصول لإشعارات مستخدم آخر.' });
          return true;
        }

        const notifications = await socialManager.getNotifications(username);
        sendJson(res, 200, { ok: true, notifications });
        return true;
      }

      // 18. Notifications: POST /api/notifications/read-all
      if (pathname === '/api/notifications/read-all' && method === 'POST') {
        const auth = getAuthUser(req);
        if (!auth) {
          sendJson(res, 401, { ok: false, error: 'غير مصرح.' });
          return true;
        }

        await socialManager.markAllAsRead(auth.username);
        sendJson(res, 200, { ok: true, message: 'تم تعليم جميع الإشعارات كمقروءة.' });
        return true;
      }

      // 19. Notifications: POST /api/notifications (Create notification)
      if (pathname === '/api/notifications' && method === 'POST') {
        const body = await readJsonBody(req);
        const auth = getAuthUser(req);
        const sender = auth ? auth.username : 'system';

        const notif = await socialManager.addNotification(body.targetUsername, {
          ...body,
          senderUsername: sender,
        });
        sendJson(res, 200, { ok: true, notification: notif });
        return true;
      }

      // Route not handled
      sendJson(res, 404, { error: `Endpoint not found: ${pathname}` });
      return true;
    } catch (err) {
      console.error(`[ApiRouter] Error handling ${method} ${pathname}:`, err);
      sendJson(res, 500, { error: 'Internal server error', details: err.message });
      return true;
    }
  }
}

module.exports = new ApiRouter();
