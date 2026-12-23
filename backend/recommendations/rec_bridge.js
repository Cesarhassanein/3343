const path = require('path');
const { pathToFileURL } = require('url');
const supabaseAdmin = require('../database/supabase_admin');
const config = require('../config');

class WadiqRecBridge {
  constructor() {
    this._enginePromise = null;
    this._syncedAt = 0;
  }

  async getEngine() {
    if (!this._enginePromise) {
      this._enginePromise = (async () => {
        const fs = require('fs');
        const bundledPath = path.resolve(__dirname, 'engine', 'src', 'engine.mjs');
        const siblingPath = path.resolve(__dirname, '..', '..', '..', 'wadiq-recommendation-engine', 'src', 'engine.mjs');
        const enginePath = fs.existsSync(bundledPath) ? bundledPath : siblingPath;
        const mod = await import(pathToFileURL(enginePath).href);
        const dataFile = path.join(config.cache.dir, 'wadiq_rec_engine.json');
        return new mod.WadiqRecommendationEngine({ dataFile });
      })();
    }
    return this._enginePromise;
  }

  async syncFromSupabaseIfNeeded(force = false) {
    const engine = await this.getEngine();
    const now = Date.now();
    if (!force && now - this._syncedAt < 60_000) return engine;
    this._syncedAt = now;

    if (!supabaseAdmin.isConfigured) return engine;

    try {
      const [profiles, posts, reels] = await Promise.all([
        supabaseAdmin.select('profiles', 'select=id,username,full_name,role,bio&limit=500').catch(() => []),
        supabaseAdmin.select('posts', 'select=id,author_username,content,likes_count,comments_count,reposts_count,created_at,expires_at&order=created_at.desc&limit=300').catch(() => []),
        supabaseAdmin.select('reels', 'select=id,creator_username,caption,likes_count,views_count,created_at&order=created_at.desc&limit=200').catch(() => []),
      ]);

      if (Array.isArray(profiles)) {
        for (const p of profiles) {
          const uname = (p.username || '').toString().toLowerCase().trim();
          if (!uname) continue;
          engine.upsertUser({
            id: uname,
            username: uname,
            fullName: p.full_name || uname,
            isEducator: String(p.role || '').includes('مدرس') || String(p.role || '').includes('أستاذ'),
          });
        }
      }

      if (Array.isArray(posts)) {
        for (const post of posts) {
          const author = (post.author_username || '').toString().toLowerCase().trim();
          if (!post.id || !author) continue;
          if (!engine.store.getUser(author)) {
            engine.upsertUser({ id: author, username: author, fullName: author });
          }
          engine.upsertItem({
            id: String(post.id),
            type: 'post',
            authorId: author,
            text: post.content || '',
            likesCount: Number(post.likes_count || 0),
            commentsCount: Number(post.comments_count || 0),
            repostsCount: Number(post.reposts_count || 0),
            createdAt: Date.parse(post.created_at || '') || Date.now(),
            expiresAt: post.expires_at ? Date.parse(post.expires_at) : null,
          });
        }
      }

      if (Array.isArray(reels)) {
        for (const reel of reels) {
          const creator = (reel.creator_username || '').toString().toLowerCase().trim();
          if (!reel.id || !creator) continue;
          if (!engine.store.getUser(creator)) {
            engine.upsertUser({ id: creator, username: creator, fullName: creator });
          }
          engine.upsertItem({
            id: String(reel.id),
            type: 'reel',
            authorId: creator,
            text: reel.caption || '',
            likesCount: Number(reel.likes_count || 0),
            viewsCount: Number(reel.views_count || 0),
            createdAt: Date.parse(reel.created_at || '') || Date.now(),
          });
        }
      }
    } catch (_) {}

    return engine;
  }
}

module.exports = new WadiqRecBridge();
