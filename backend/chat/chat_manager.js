const fs = require('fs');
const path = require('path');
const config = require('../config');
const supabaseAdmin = require('../database/supabase_admin');

const CHAT_STORE_PATH = path.join(config.cache.dir, 'wadiq_chats_backup.json');

class ChatManager {
  constructor() {
    this._cache = { conversations: {}, messages: {} };
    this._typing = {}; // { convId: { username: timestampMs } }
    this._presence = {}; // { username: lastSeenMs }
    this._lastSentByConvUser = {}; // { `${convId}:${username}`: timestampMs }
    this._loadLocalCache();
  }

  _cleanRow(row) {
    if (!row || typeof row !== 'object') return {};
    const out = {};
    for (const [k, v] of Object.entries(row)) {
      if (v !== null && v !== undefined) out[k] = v;
    }
    return out;
  }

  touchPresence(username) {
    const u = this._norm(username);
    if (u) this._presence[u] = Date.now();
  }

  getPresence(username) {
    const u = this._norm(username);
    const ts = this._presence[u] || 0;
    const online = ts > 0 && (Date.now() - ts) < 35000;
    return { username: u, online, lastSeenAt: ts ? new Date(ts).toISOString() : null };
  }

  setTyping(convId, username, isTyping = true) {
    const u = this._norm(username);
    if (!convId || !u) return;
    if (!this._typing[convId]) this._typing[convId] = {};
    if (isTyping) {
      this._typing[convId][u] = Date.now();
    } else {
      delete this._typing[convId][u];
    }
  }

  getTypingUsers(convId, excludeUsername) {
    const ex = this._norm(excludeUsername);
    const map = this._typing[convId] || {};
    const now = Date.now();
    const active = [];
    for (const [u, ts] of Object.entries(map)) {
      if (now - ts < 6000 && u !== ex) active.push(u);
    }
    return active;
  }

  _loadLocalCache() {
    try {
      if (fs.existsSync(CHAT_STORE_PATH)) {
        const raw = JSON.parse(fs.readFileSync(CHAT_STORE_PATH, 'utf8'));
        if (raw && typeof raw === 'object') {
          this._cache.conversations = raw.conversations || {};
          this._cache.messages = raw.messages || {};
        }
      }
    } catch (_) {}
  }

  _saveLocalCache() {
    try {
      fs.writeFileSync(CHAT_STORE_PATH, JSON.stringify(this._cache), 'utf8');
    } catch (_) {}
  }

  _norm(u) {
    return String(u || '').replace(/^@/, '').trim().toLowerCase();
  }

  _isOwnerOrAdmin(conv, username) {
    const uname = this._norm(username);
    if (!conv || !uname) return false;
    const owner = this._norm(conv.owner_username);
    const admins = Array.isArray(conv.admin_usernames) ? conv.admin_usernames.map(m => this._norm(m)) : [];
    return owner === uname || admins.includes(uname);
  }

  canAccessConversation(convId, conv, username) {
    const uname = this._norm(username);
    if (!uname || !convId) return false;
    if (convId.startsWith('direct_')) {
      const rest = this._norm(convId.substring('direct_'.length));
      if (rest === uname || rest.startsWith(`${uname}_`) || rest.endsWith(`_${uname}`)) {
        return true;
      }
      if (conv && Array.isArray(conv.member_usernames)) {
        return conv.member_usernames.map(m => this._norm(m)).includes(uname);
      }
      return false;
    }
    if (!conv) return convId.startsWith('channel_') || convId.startsWith('group_');
    const banned = Array.isArray(conv.banned_usernames) ? conv.banned_usernames.map(m => this._norm(m)) : [];
    if (banned.includes(uname)) return false;
    if (conv.is_channel) return true;
    const owner = this._norm(conv.owner_username);
    const members = Array.isArray(conv.member_usernames) ? conv.member_usernames.map(m => this._norm(m)) : [];
    const admins = Array.isArray(conv.admin_usernames) ? conv.admin_usernames.map(m => this._norm(m)) : [];
    return owner === uname || members.includes(uname) || admins.includes(uname);
  }

  canPostInConversation(convId, conv, username) {
    const uname = this._norm(username);
    if (!this.canAccessConversation(convId, conv, uname)) return false;
    if (convId.startsWith('channel_') || (conv && conv.is_channel)) {
      if (!conv) return true;
      return !conv.owner_username || this._isOwnerOrAdmin(conv, uname);
    }
    if (conv && Array.isArray(conv.restricted_usernames)) {
      const restricted = conv.restricted_usernames.map(m => this._norm(m));
      if (restricted.includes(uname)) return false;
    }
    return true;
  }

  async _fetchConversationFromSupabase(convId) {
    if (!supabaseAdmin.isConfigured || !convId) return null;
    try {
      const rows = await supabaseAdmin.select('conversations', `id=eq.${encodeURIComponent(convId)}&limit=1`);
      if (rows && rows.length > 0) return rows[0];
    } catch (_) {}
    return null;
  }

  async _upsertConversationToSupabase(conv, actorId = null) {
    if (!supabaseAdmin.isConfigured || !conv || !conv.id) return;
    try {
      const existing = await this._fetchConversationFromSupabase(conv.id);
      const payload = {
        id: conv.id,
        name: conv.name || conv.id,
        username: conv.username || '',
        description: conv.description || '',
        avatar_url: conv.avatar_url || '',
        is_group: Boolean(conv.is_group),
        is_channel: Boolean(conv.is_channel),
        owner_username: conv.owner_username || null,
        admin_usernames: Array.isArray(conv.admin_usernames) ? conv.admin_usernames : [],
        member_usernames: Array.isArray(conv.member_usernames) ? conv.member_usernames : [],
        banned_usernames: Array.isArray(conv.banned_usernames) ? conv.banned_usernames : [],
        restricted_usernames: Array.isArray(conv.restricted_usernames) ? conv.restricted_usernames : [],
        last_message: conv.last_message || '',
        updated_at: new Date().toISOString(),
      };
      if (existing) {
        await supabaseAdmin.update('conversations', payload, `id=eq.${encodeURIComponent(conv.id)}`);
      } else {
        await supabaseAdmin.insert('conversations', {
          ...payload,
          created_by: actorId || null,
        });
      }
    } catch (err) {
      // Graceful fallback if optional columns haven't been migrated yet
      try {
        const existing = await this._fetchConversationFromSupabase(conv.id);
        if (!existing) {
          await supabaseAdmin.insert('conversations', { id: conv.id, created_by: actorId || null });
        } else {
          await supabaseAdmin.update('conversations', { updated_at: new Date().toISOString() }, `id=eq.${encodeURIComponent(conv.id)}`);
        }
      } catch (_) {}
    }
  }

  async getConversation(convId) {
    const cached = this._cache.conversations[convId];
    const remote = await this._fetchConversationFromSupabase(convId);
    if (remote) {
      const merged = { ...(cached || {}), ...remote };
      this._cache.conversations[convId] = merged;
      return merged;
    }
    return cached || null;
  }

  async getUserConversations(username) {
    const uname = this._norm(username);
    if (supabaseAdmin.isConfigured) {
      try {
        const rows = await supabaseAdmin.select('conversations', 'order=updated_at.desc&limit=200');
        if (Array.isArray(rows)) {
          for (const r of rows) {
            if (r && r.id) {
              this._cache.conversations[r.id] = { ...(this._cache.conversations[r.id] || {}), ...this._cleanRow(r) };
            }
          }
          this._saveLocalCache();
        }
      } catch (_) {}
    }
    const convs = Object.values(this._cache.conversations).filter(c => this.canAccessConversation(c.id || '', c, uname));
    convs.sort((a, b) => String(b.updated_at || '').localeCompare(String(a.updated_at || '')));
    return convs;
  }

  async saveConversation(body, actorUsername, actorId) {
    const uname = this._norm(actorUsername);
    const id = String(body.id || '').trim();
    if (!id) throw new Error('معرف المحادثة مطلوب.');

    const prev = (await this.getConversation(id)) || {};
    const exists = Boolean(prev.id);
    if (exists && !this.canAccessConversation(id, prev, uname)) {
      throw new Error('ليس لديك صلاحية تعديل هذه المحادثة.');
    }

    // Only owner/admin can change group/channel admin, ban, restriction, or settings
    const isAdminAction =
      body.admin_usernames !== undefined ||
      body.banned_usernames !== undefined ||
      body.restricted_usernames !== undefined ||
      body.description !== undefined ||
      body.name !== undefined;

    if (exists && (prev.is_group || prev.is_channel) && isAdminAction && !this._isOwnerOrAdmin(prev, uname)) {
      throw new Error('فقط المالك أو المشرفون يمكنهم تعديل إعدادات وصلاحيات المساحة.');
    }

    const prevMembers = Array.isArray(prev.member_usernames) ? prev.member_usernames.map(m => this._norm(m)) : [];
    const newMembers = Array.isArray(body.member_usernames) ? body.member_usernames.map(m => this._norm(m)) : [];
    const mergedMembers = exists && (prev.is_group || prev.is_channel) && this._isOwnerOrAdmin(prev, uname) && Array.isArray(body.member_usernames)
      ? Array.from(new Set(newMembers.filter(Boolean)))
      : Array.from(new Set([...prevMembers, ...newMembers, uname].filter(Boolean)));

    const updated = {
      ...prev,
      ...body,
      id,
      owner_username: prev.owner_username || this._norm(body.owner_username) || uname,
      member_usernames: mergedMembers,
      updated_at: new Date().toISOString(),
    };

    this._cache.conversations[id] = updated;
    this._saveLocalCache();
    await this._upsertConversationToSupabase(updated, actorId);
    return updated;
  }

  async joinConversation(convId, name, actorUsername, actorId) {
    const uname = this._norm(actorUsername);
    if (convId.startsWith('direct_') && !this.canAccessConversation(convId, null, uname)) {
      throw new Error('لا يمكنك الانضمام إلى محادثة خاصة لا تنتمي إليها.');
    }
    let conv = await this.getConversation(convId);
    if (!conv) {
      conv = {
        id: convId,
        name: name || convId.replace(/^(channel_|group_)/, ''),
        username: convId.replace(/^(channel_|group_)/, ''),
        is_channel: convId.startsWith('channel_'),
        is_group: convId.startsWith('group_'),
        member_usernames: [],
        admin_usernames: [],
        banned_usernames: [],
        restricted_usernames: [],
      };
    }
    const banned = Array.isArray(conv.banned_usernames) ? conv.banned_usernames.map(m => this._norm(m)) : [];
    if (banned.includes(uname)) {
      throw new Error('أنت محظور من هذه المساحة.');
    }
    const members = Array.isArray(conv.member_usernames) ? conv.member_usernames.map(m => this._norm(m)) : [];
    if (!members.includes(uname)) members.push(uname);
    conv.member_usernames = members;
    conv.updated_at = new Date().toISOString();
    this._cache.conversations[convId] = conv;
    this._saveLocalCache();

    // Send welcome message if enabled
    if (conv.welcome_enabled && conv.welcome_message && String(conv.welcome_message).trim()) {
      const welcomeText = String(conv.welcome_message).trim().replace('{user}', `@${uname}`);
      if (!this._cache.messages[convId]) this._cache.messages[convId] = [];
      this._cache.messages[convId].push({
        id: `welcome_${Date.now()}_${uname}`,
        conversation_id: convId,
        sender_username: conv.owner_username || 'system',
        content: `👋 ${welcomeText}`,
        delivery_status: 'delivered',
        created_at: new Date().toISOString(),
      });
      this._saveLocalCache();
    }

    this._upsertConversationToSupabase(conv, actorId).catch(() => {});
    return conv;
  }

  async leaveConversation(convId, actorUsername, actorId) {
    const uname = this._norm(actorUsername);
    const conv = await this.getConversation(convId);
    if (!conv) throw new Error('المحادثة غير موجودة.');
    conv.member_usernames = (Array.isArray(conv.member_usernames) ? conv.member_usernames : [])
      .map(m => this._norm(m))
      .filter(m => m !== uname);
    conv.admin_usernames = (Array.isArray(conv.admin_usernames) ? conv.admin_usernames : [])
      .map(m => this._norm(m))
      .filter(m => m !== uname || this._norm(conv.owner_username) === uname);
    conv.updated_at = new Date().toISOString();
    this._cache.conversations[convId] = conv;
    this._saveLocalCache();

    // Send welcome message if enabled
    if (conv.welcome_enabled && conv.welcome_message && String(conv.welcome_message).trim()) {
      const welcomeText = String(conv.welcome_message).trim().replace('{user}', `@${uname}`);
      if (!this._cache.messages[convId]) this._cache.messages[convId] = [];
      this._cache.messages[convId].push({
        id: `welcome_${Date.now()}_${uname}`,
        conversation_id: convId,
        sender_username: conv.owner_username || 'system',
        content: `👋 ${welcomeText}`,
        delivery_status: 'delivered',
        created_at: new Date().toISOString(),
      });
      this._saveLocalCache();
    }

    this._upsertConversationToSupabase(conv, actorId).catch(() => {});
    return conv;
  }

  async searchPublicSpaces(query) {
    const q = this._norm(query);
    if (supabaseAdmin.isConfigured) {
      try {
        const rows = await supabaseAdmin.select('conversations', 'or=(is_channel.eq.true,is_group.eq.true)&order=updated_at.desc&limit=100');
        if (Array.isArray(rows)) {
          for (const r of rows) {
            if (r && r.id) this._cache.conversations[r.id] = { ...(this._cache.conversations[r.id] || {}), ...this._cleanRow(r) };
          }
        }
      } catch (_) {}
    }
    const spaces = Object.values(this._cache.conversations).filter((c) => {
      if (!c.is_channel && !c.is_group) return false;
      if (!q) return true;
      return (
        String(c.name || '').toLowerCase().includes(q) ||
        String(c.username || '').toLowerCase().includes(q) ||
        String(c.description || '').toLowerCase().includes(q)
      );
    });
    spaces.sort((a, b) => String(b.updated_at || '').localeCompare(String(a.updated_at || '')));
    return spaces;
  }

  async getMessages(convId, actorUsername) {
    const conv = await this.getConversation(convId);
    if (!this.canAccessConversation(convId, conv, actorUsername)) {
      throw new Error('غير مصرح لك بقراءة رسائل هذه المحادثة.');
    }

    const byId = new Map();
    const cached = this._cache.messages[convId] || [];
    for (const m of cached) {
      if (m && !m.deleted_at) {
        const key = m.client_msg_id || m.id;
        byId.set(key, m);
      }
    }

    if (supabaseAdmin.isConfigured) {
      try {
        const rows = await supabaseAdmin.select(
          'messages',
          `conversation_id=eq.${encodeURIComponent(convId)}&deleted_at=is.null&order=created_at.asc&limit=500`
        );
        if (Array.isArray(rows)) {
          for (const r of rows) {
            const key = r.client_msg_id || r.id;
            const prev = byId.get(key) || {};
            byId.set(key, {
              ...prev,
              ...r,
              id: r.client_msg_id || r.id,
              server_id: r.id,
            });
          }
        }
      } catch (_) {}
    }

    const list = Array.from(byId.values());
    list.sort((a, b) => String(a.created_at || '').localeCompare(String(b.created_at || '')));
    this._cache.messages[convId] = list;
    return list;
  }

  async saveMessage(body, actorUsername, actorId) {
    const convId = String(body.conversation_id || body.conversationId || '').trim();
    if (!convId) throw new Error('Missing conversationId');

    const existingConv = await this.getConversation(convId);
    if (!this.canPostInConversation(convId, existingConv, actorUsername)) {
      throw new Error('ليس لديك صلاحية الإرسال في هذه المحادثة.');
    }

    const sender = this._norm(actorUsername);
    const isAdmin = existingConv && this._isOwnerOrAdmin(existingConv, sender);

    // Enforce group media, link, and slow-mode rules on server
    if (existingConv && existingConv.is_group && !isAdmin) {
      const mType = String(body.media_type || '');
      if (existingConv.allow_media === false && (mType === 'image' || mType === 'video' || mType === 'file' || mType === 'voice' || body.is_voice)) {
        throw new Error('إرسال الوسائط مقيد في هذه المجموعة.');
      }
      const txt = String(body.content || '');
      if (existingConv.allow_links === false && /https?:\/\/|www\./i.test(txt)) {
        throw new Error('إرسال الروابط ممنوع في هذه المجموعة.');
      }
      const slowSec = Number(existingConv.slow_mode_seconds || 0);
      if (slowSec > 0) {
        const key = `${convId}:${sender}`;
        const lastTs = this._lastSentByConvUser[key] || 0;
        const diffSec = (Date.now() - lastTs) / 1000;
        if (diffSec < slowSec) {
          throw new Error(`الوضع البطيء مفعل: انتظر ${Math.ceil(slowSec - diffSec)} ثانية قبل الإرسال.`);
        }
        this._lastSentByConvUser[key] = Date.now();
      }
    }

    const recipient = this._norm(body.recipient_username);
    const nowIso = body.created_at || new Date().toISOString();
    const clientMsgId = String(body.id || `msg_${Date.now()}`);

    const safeMessage = {
      ...body,
      id: clientMsgId,
      client_msg_id: clientMsgId,
      conversation_id: convId,
      sender_id: actorId,
      sender_username: sender,
      recipient_username: recipient || null,
      delivery_status: body.delivery_status || 'sent',
      created_at: nowIso,
    };

    const conv = existingConv || {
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
      (Array.isArray(conv.member_usernames) ? conv.member_usernames : []).map(m => this._norm(m))
    );
    if (sender) memberSet.add(sender);
    if (recipient && !conv.is_channel && !conv.is_group) memberSet.add(recipient);
    const previewText = body.is_voice
      ? `🎤 تسجيل صوتي (${body.voice_duration || '0:01'})`
      : (String(body.content || '').trim() || (body.media_type === 'image' ? '📷 صورة' : 'مرفق'));
    conv.last_message = previewText;
    conv.time = body.time || conv.time || 'الآن';
    conv.member_usernames = Array.from(memberSet);
    conv.updated_at = nowIso;

    this._cache.conversations[convId] = conv;
    if (!this._cache.messages[convId]) this._cache.messages[convId] = [];
    const list = this._cache.messages[convId];
    const existingIdx = list.findIndex(m => m.id === clientMsgId || m.client_msg_id === clientMsgId);
    if (existingIdx !== -1) {
      if (this._norm(list[existingIdx].sender_username) !== sender) {
        throw new Error('لا يمكنك تعديل رسالة مستخدم آخر.');
      }
      list[existingIdx] = { ...list[existingIdx], ...safeMessage };
    } else {
      list.push(safeMessage);
    }
    list.sort((a, b) => String(a.created_at || '').localeCompare(String(b.created_at || '')));
    this._saveLocalCache();

    // Persist conversation & message to Supabase asynchronously so UI delivery is instant
    (async () => {
      try {
        await this._upsertConversationToSupabase(conv, actorId);
        if (supabaseAdmin.isConfigured) {
          try {
            await supabaseAdmin.insert('messages', {
              conversation_id: convId,
              sender_id: actorId || null,
              sender_username: sender,
              recipient_username: recipient || null,
              content: String(safeMessage.content || ''),
              media_url: safeMessage.media_url || null,
              is_read: false,
              client_msg_id: clientMsgId,
              media_type: safeMessage.media_type || null,
              is_voice: Boolean(safeMessage.is_voice),
              voice_duration: safeMessage.voice_duration || null,
              delivery_status: 'delivered',
              created_at: nowIso,
            });
          } catch (_) {
            try {
              await supabaseAdmin.insert('messages', {
                conversation_id: convId,
                sender_id: actorId || null,
                sender_username: sender,
                recipient_username: recipient || null,
                content: String(safeMessage.content || ''),
                media_url: safeMessage.media_url || null,
                is_read: false,
                created_at: nowIso,
              });
            } catch (err) {
              console.error('[ChatManager] Supabase insert message error:', err.message);
            }
          }
        }
      } catch (_) {}
    })();

    return safeMessage;
  }

  async deleteMessage(convId, msgId, actorUsername) {
    const uname = this._norm(actorUsername);
    const conv = await this.getConversation(convId);
    if (!this.canAccessConversation(convId, conv, uname)) {
      throw new Error('غير مصرح.');
    }
    const list = this._cache.messages[convId] || [];
    const idx = list.findIndex(m => m.id === msgId || m.client_msg_id === msgId || m.server_id === msgId);
    if (idx !== -1) {
      const target = list[idx];
      const isSender = this._norm(target.sender_username) === uname;
      const isSpaceAdmin = (conv && (conv.is_group || conv.is_channel)) && this._isOwnerOrAdmin(conv, uname);
      if (!isSender && !isSpaceAdmin) {
        throw new Error('لا تملك صلاحية حذف هذه الرسالة.');
      }
      list.splice(idx, 1);
      this._saveLocalCache();
    }
    if (supabaseAdmin.isConfigured) {
      try {
        await supabaseAdmin.update(
          'messages',
          { deleted_at: new Date().toISOString() },
          `conversation_id=eq.${encodeURIComponent(convId)}&or=(client_msg_id.eq.${encodeURIComponent(msgId)},id.eq.${encodeURIComponent(msgId)})`
        );
      } catch (_) {}
    }
    return true;
  }

  async editMessage(convId, msgId, actorUsername, newContent) {
    const uname = this._norm(actorUsername);
    const content = String(newContent || '').trim();
    if (!content) throw new Error('نص الرسالة لا يمكن أن يكون فارغاً.');
    const conv = await this.getConversation(convId);
    if (!this.canAccessConversation(convId, conv, uname)) {
      throw new Error('غير مصرح.');
    }
    const list = this._cache.messages[convId] || [];
    const idx = list.findIndex(m => m.id === msgId || m.client_msg_id === msgId || m.server_id === msgId);
    if (idx === -1) throw new Error('الرسالة غير موجودة.');
    if (this._norm(list[idx].sender_username) !== uname) {
      throw new Error('لا يمكنك تعديل رسالة مستخدم آخر.');
    }
    list[idx].content = content;
    list[idx].is_edited = true;
    list[idx].edited_at = new Date().toISOString();
    this._saveLocalCache();

    if (supabaseAdmin.isConfigured) {
      try {
        await supabaseAdmin.update(
          'messages',
          { content, is_edited: true, edited_at: list[idx].edited_at },
          `conversation_id=eq.${encodeURIComponent(convId)}&or=(client_msg_id.eq.${encodeURIComponent(msgId)},id.eq.${encodeURIComponent(msgId)})`
        );
      } catch (_) {}
    }
    return list[idx];
  }

  async markRead(convId, actorUsername) {
    const uname = this._norm(actorUsername);
    const conv = await this.getConversation(convId);
    if (!this.canAccessConversation(convId, conv, uname)) return false;
    const list = this._cache.messages[convId] || [];
    let changed = false;
    for (const m of list) {
      if (this._norm(m.sender_username) !== uname && !m.is_read) {
        m.is_read = true;
        m.delivery_status = 'read';
        changed = true;
      }
    }
    if (changed) this._saveLocalCache();
    if (supabaseAdmin.isConfigured) {
      try {
        await supabaseAdmin.update(
          'messages',
          { is_read: true, delivery_status: 'read' },
          `conversation_id=eq.${encodeURIComponent(convId)}&sender_username=neq.${encodeURIComponent(uname)}&is_read=eq.false`
        );
      } catch (_) {}
    }
    return true;
  }

  async reactMessage(convId, msgId, emoji, add, actorUsername) {
    const conv = await this.getConversation(convId);
    if (!this.canAccessConversation(convId, conv, actorUsername)) {
      throw new Error('غير مصرح لك بالتفاعل في هذه المحادثة.');
    }
    const uname = this._norm(actorUsername);
    if (convId && msgId && Array.isArray(this._cache.messages[convId])) {
      const msg = this._cache.messages[convId].find(m => m.id === msgId || m.client_msg_id === msgId);
      if (msg) {
        // Enforce 1 reaction per user stored as "emoji|username"
        const raw = Array.isArray(msg.reactions) ? [...msg.reactions] : [];
        const filtered = raw.filter((r) => {
          const s = String(r);
          if (s.includes('|')) {
            return s.split('|')[1] !== uname;
          }
          return true;
        });
        if (add) {
          filtered.push(`${emoji}|${uname}`);
        }
        msg.reactions = filtered;
        this._saveLocalCache();
      }
    }
    return true;
  }

  async pinMessage(convId, msgId, msgText, actorUsername) {
    const conv = await this.getConversation(convId);
    if (!this.canAccessConversation(convId, conv, actorUsername)) {
      throw new Error('غير مصرح.');
    }
    if (conv) {
      conv.pinned_message_id = msgId || null;
      conv.pinned_message_text = msgText || null;
      conv.updated_at = new Date().toISOString();
      this._cache.conversations[convId] = conv;
      this._saveLocalCache();
    }
    return conv;
  }

  incrementView(convId, msgId, actorUsername) {
    const conv = this._cache.conversations[convId];
    if (!conv || !msgId) return 0;
    if (!conv.views_by_msg) conv.views_by_msg = {};
    if (!Array.isArray(conv.views_by_msg[msgId])) conv.views_by_msg[msgId] = [];
    const u = this._norm(actorUsername);
    if (u && !conv.views_by_msg[msgId].includes(u)) {
      conv.views_by_msg[msgId].push(u);
      this._saveLocalCache();
    }
    return conv.views_by_msg[msgId].length;
  }
}

module.exports = new ChatManager();
