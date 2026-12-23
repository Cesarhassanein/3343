const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const config = require('../config');
const supabaseAdmin = require('../database/supabase_admin');
const tokenManager = require('../auth/token_manager');
const chatManager = require('../chat/chat_manager');

const FLAGS_PATH = path.join(config.cache.dir, 'feature_flags.json');
const BANNED_USERS_PATH = path.join(config.cache.dir, 'banned_users.json');
const AUDIT_LOGS_PATH = path.join(config.cache.dir, 'admin_audit_logs.json');
const REPORTS_PATH = path.join(config.cache.dir, 'moderation_reports.json');

const DEFAULT_FLAGS = {
  messaging: true,
  posts: true,
  reels: true,
  publishing: true,
  groups: true,
  channels: true,
};

class AdminManager {
  constructor() {
    this.flags = { ...DEFAULT_FLAGS };
    this.userStatuses = {}; // username -> { status: 'active'|'banned'|'suspended', reason, updatedAt }
    this.auditLogs = [];
    this.localReports = [];
    this._loadState();
  }

  _loadState() {
    try {
      if (fs.existsSync(FLAGS_PATH)) {
        const raw = JSON.parse(fs.readFileSync(FLAGS_PATH, 'utf8'));
        if (raw && typeof raw === 'object') this.flags = { ...DEFAULT_FLAGS, ...raw };
      }
    } catch (_) {}
    try {
      if (fs.existsSync(BANNED_USERS_PATH)) {
        const raw = JSON.parse(fs.readFileSync(BANNED_USERS_PATH, 'utf8'));
        if (raw && typeof raw === 'object') this.userStatuses = raw;
      }
    } catch (_) {}
    try {
      if (fs.existsSync(AUDIT_LOGS_PATH)) {
        const raw = JSON.parse(fs.readFileSync(AUDIT_LOGS_PATH, 'utf8'));
        if (Array.isArray(raw)) this.auditLogs = raw;
      }
    } catch (_) {}
    try {
      if (fs.existsSync(REPORTS_PATH)) {
        const raw = JSON.parse(fs.readFileSync(REPORTS_PATH, 'utf8'));
        if (Array.isArray(raw)) this.localReports = raw;
      }
    } catch (_) {}
  }

  _saveFlags() {
    try {
      fs.mkdirSync(path.dirname(FLAGS_PATH), { recursive: true });
      fs.writeFileSync(FLAGS_PATH, JSON.stringify(this.flags, null, 2));
    } catch (_) {}
  }

  _saveUserStatuses() {
    try {
      fs.mkdirSync(path.dirname(BANNED_USERS_PATH), { recursive: true });
      fs.writeFileSync(BANNED_USERS_PATH, JSON.stringify(this.userStatuses, null, 2));
    } catch (_) {}
  }

  _saveAuditLogs() {
    try {
      fs.mkdirSync(path.dirname(AUDIT_LOGS_PATH), { recursive: true });
      fs.writeFileSync(AUDIT_LOGS_PATH, JSON.stringify(this.auditLogs.slice(0, 500), null, 2));
    } catch (_) {}
  }

  logAdminAction(adminUsername, action, target = '', details = {}) {
    this.auditLogs.unshift({
      id: `adm_${Date.now()}_${crypto.randomBytes(3).toString('hex')}`,
      admin: adminUsername,
      action,
      target,
      details,
      createdAt: new Date().toISOString(),
    });
    if (this.auditLogs.length > 500) this.auditLogs.length = 500;
    this._saveAuditLogs();
  }

  getFeatureFlags() {
    return { ...this.flags };
  }

  isFeatureEnabled(key) {
    return this.flags[key] !== false;
  }

  setFeatureFlag(key, enabled, adminUsername) {
    if (!Object.prototype.hasOwnProperty.call(DEFAULT_FLAGS, key)) {
      throw new Error('ميزة غير معروفة.');
    }
    this.flags[key] = Boolean(enabled);
    this._saveFlags();
    this.logAdminAction(adminUsername, enabled ? 'enable_feature' : 'disable_feature', key, { enabled: Boolean(enabled) });
    return { ...this.flags };
  }

  isUserBlocked(username) {
    const clean = String(username || '').replace(/^@/, '').trim().toLowerCase();
    const rec = this.userStatuses[clean];
    return rec && (rec.status === 'banned' || rec.status === 'suspended') ? rec : null;
  }

  _adminSecret() {
    return process.env.ADMIN_JWT_SECRET || `${tokenManager.jwtSecret}_admin_isolated`;
  }

  _b64u(str) {
    return Buffer.from(str).toString('base64').replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
  }

  _b64uDec(str) {
    let s = str.replace(/-/g, '+').replace(/_/g, '/');
    while (s.length % 4) s += '=';
    return Buffer.from(s, 'base64').toString('utf8');
  }

  loginAdmin(username, password) {
    const expectedUser = (process.env.ADMIN_USERNAME || 'wadiq_admin').trim().toLowerCase();
    const expectedPass = process.env.ADMIN_PASSWORD || '';
    if (!expectedPass || expectedPass.length < 8) {
      throw new Error('لم يتم تهيئة ADMIN_PASSWORD في متغيرات البيئة.');
    }
    const cleanU = String(username || '').trim().toLowerCase();
    const passBuf = Buffer.from(String(password || ''));
    const expBuf = Buffer.from(expectedPass);
    if (cleanU !== expectedUser || passBuf.length !== expBuf.length || !crypto.timingSafeEqual(passBuf, expBuf)) {
      throw new Error('بيانات دخول الإدارة غير صحيحة.');
    }

    const now = Math.floor(Date.now() / 1000);
    const header = this._b64u(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
    const payload = this._b64u(JSON.stringify({
      sub: `admin:${cleanU}`,
      username: cleanU,
      isAdmin: true,
      role: 'super_admin',
      iat: now,
      exp: now + 4 * 3600,
    }));
    const sig = crypto.createHmac('sha256', this._adminSecret()).update(`${header}.${payload}`).digest('base64')
      .replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
    this.logAdminAction(cleanU, 'admin_login', cleanU);
    return { token: `${header}.${payload}.${sig}`, admin: { username: cleanU, role: 'super_admin' } };
  }

  verifyAdminToken(req) {
    const authHeader = (req.headers['authorization'] || '').toString();
    if (!authHeader.startsWith('Bearer ')) return null;
    const token = authHeader.substring(7).trim();
    const parts = token.split('.');
    if (parts.length !== 3) return null;
    const [h, p, s] = parts;
    const expected = crypto.createHmac('sha256', this._adminSecret()).update(`${h}.${p}`).digest('base64')
      .replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
    if (s !== expected) return null;
    try {
      const data = JSON.parse(this._b64uDec(p));
      if (!data.isAdmin || data.role !== 'super_admin') return null;
      if (data.exp && data.exp < Math.floor(Date.now() / 1000)) return null;
      return data;
    } catch (_) {
      return null;
    }
  }

  async getStats() {
    let usersCount = 0;
    let postsCount = 0;
    let reelsCount = 0;
    let activeSessionsCount = 0;
    let reportsCount = 0;

    if (supabaseAdmin.isConfigured) {
      try {
        const [users, posts, reels, sessions] = await Promise.all([
          supabaseAdmin.select('profiles', 'select=id').catch(() => []),
          supabaseAdmin.select('posts', 'select=id').catch(() => []),
          supabaseAdmin.select('reels', 'select=id').catch(() => []),
          supabaseAdmin.select('user_sessions', 'revoked_at=is.null&select=id').catch(() => []),
        ]);
        usersCount = Array.isArray(users) ? users.length : 0;
        postsCount = Array.isArray(posts) ? posts.length : 0;
        reelsCount = Array.isArray(reels) ? reels.length : 0;
        activeSessionsCount = Array.isArray(sessions) ? sessions.length : 0;
      } catch (_) {}
      try {
        const reports = await supabaseAdmin.select('moderation_reports', 'select=id').catch(() => []);
        reportsCount = Array.isArray(reports) ? reports.length : 0;
      } catch (_) {}
    }

    const spaces = await chatManager.searchPublicSpaces('');
    return {
      usersCount,
      postsCount,
      reelsCount,
      activeSessionsCount,
      reportsCount,
      spacesCount: spaces.length,
      flags: this.getFeatureFlags(),
    };
  }

  async listUsers() {
    if (!supabaseAdmin.isConfigured) return [];
    const rows = await supabaseAdmin.select('profiles', 'order=created_at.desc&limit=200&select=id,username,full_name,role,created_at');
    return (Array.isArray(rows) ? rows : []).map(u => {
      const st = this.userStatuses[String(u.username || '').toLowerCase()] || { status: 'active' };
      return { ...u, accountStatus: st.status, reason: st.reason || '' };
    });
  }

  async setUserStatus(username, status, reason, adminUsername) {
    const clean = String(username || '').replace(/^@/, '').trim().toLowerCase();
    if (!clean) throw new Error('اسم المستخدم مطلوب.');
    if (!['active', 'banned', 'suspended'].includes(status)) {
      throw new Error('حالة الحساب غير صالحة.');
    }
    this.userStatuses[clean] = { status, reason: reason || '', updatedAt: new Date().toISOString() };
    this._saveUserStatuses();

    if ((status === 'banned' || status === 'suspended') && supabaseAdmin.isConfigured) {
      try {
        const profiles = await supabaseAdmin.select('profiles', `username=ilike.${encodeURIComponent(clean)}&select=id`);
        if (profiles && profiles.length > 0) {
          await tokenManager.revokeAllUserSessions(profiles[0].id);
        }
      } catch (_) {}
    }

    this.logAdminAction(adminUsername, `user_${status}`, clean, { reason });
    return this.userStatuses[clean];
  }

  async addReport({ targetType, targetId, reason, assignedTeam, reporter }) {
    const report = {
      id: `rep_${Date.now()}_${crypto.randomBytes(3).toString('hex')}`,
      target_type: String(targetType || 'post'),
      target_id: String(targetId || ''),
      reason: String(reason || ''),
      team_assigned: String(assignedTeam || 'Team Ashura'),
      reported_by: String(reporter || 'anonymous'),
      created_at: new Date().toISOString(),
      status: 'pending',
    };

    this.localReports.unshift(report);
    if (this.localReports.length > 500) this.localReports = this.localReports.slice(0, 500);
    try {
      fs.mkdirSync(path.dirname(REPORTS_PATH), { recursive: true });
      fs.writeFileSync(REPORTS_PATH, JSON.stringify(this.localReports, null, 2));
    } catch (_) {}

    const uuidRegex = /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$/;
    if (supabaseAdmin.isConfigured && uuidRegex.test(report.target_id)) {
      try {
        await supabaseAdmin.insert('moderation_reports', {
          target_type: report.target_type,
          target_id: report.target_id,
          reason: report.reason,
          team_assigned: report.team_assigned,
          reported_by: uuidRegex.test(report.reported_by) ? report.reported_by : null,
        });
      } catch (_) {}
    }

    return report;
  }

  async listReports() {
    let remote = [];
    if (supabaseAdmin.isConfigured) {
      try {
        const rows = await supabaseAdmin.select('moderation_reports', 'order=created_at.desc&limit=100&select=*');
        if (Array.isArray(rows)) remote = rows;
      } catch (_) {}
    }
    const merged = [...this.localReports, ...remote];
    merged.sort((a, b) => new Date(b.created_at || 0) - new Date(a.created_at || 0));
    return merged.slice(0, 200);
  }

  async listPosts() {
    if (!supabaseAdmin.isConfigured) return [];
    try {
      return await supabaseAdmin.select('posts', 'order=created_at.desc&limit=100&select=id,author_username,author_name,content,created_at');
    } catch (_) {
      return [];
    }
  }

  async deletePost(postId, adminUsername) {
    if (!supabaseAdmin.isConfigured) return false;
    await supabaseAdmin.delete('posts', `id=eq.${encodeURIComponent(postId)}`);
    this.logAdminAction(adminUsername, 'delete_post', postId);
    return true;
  }

  async listReels() {
    if (!supabaseAdmin.isConfigured) return [];
    try {
      return await supabaseAdmin.select('reels', 'order=created_at.desc&limit=100&select=id,creator_username,creator_name,caption,video_url,created_at');
    } catch (_) {
      return [];
    }
  }

  async deleteReel(reelId, adminUsername) {
    if (!supabaseAdmin.isConfigured) return false;
    await supabaseAdmin.delete('reels', `id=eq.${encodeURIComponent(reelId)}`);
    this.logAdminAction(adminUsername, 'delete_reel', reelId);
    return true;
  }
}

module.exports = new AdminManager();
