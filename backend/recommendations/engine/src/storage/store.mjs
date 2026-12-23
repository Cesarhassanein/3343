import fs from 'node:fs';
import path from 'node:path';
import { computeSignalStrength, normalizeSignalType } from '../core/signals.mjs';
import { extractTopicsFromText, buildUserInterestVector } from '../core/interests.mjs';
import { LruCache } from '../cache/lruCache.mjs';

/**
 * Sharded/Indexed Data Store with atomic JSON snapshot persistence and LRU caching.
 * Designed with clean repository interfaces so it can be backed by PostgreSQL/Supabase + Redis
 * without changing any ranking pipeline code.
 */
export class RecommendationStore {
  constructor({ dataFile = null } = {}) {
    this.dataFile = dataFile;
    this.users = new Map(); // userId -> user object
    this.items = new Map(); // itemId -> post/reel object
    this.eventsByUser = new Map(); // userId -> Array<event>
    this.following = new Map(); // userId -> Set<authorId>
    this.followers = new Map(); // authorId -> Set<userId>
    this.blocks = new Map(); // userId -> Set<authorId>
    this.mutes = new Map(); // userId -> Set<authorId>
    this.negativeItems = new Map(); // userId -> Set<itemId>
    this.interactionAffinity = new Map(); // `${viewerId}:${authorId}` -> float
    this.itemsByAuthor = new Map(); // authorId -> Set<itemId>
    this.itemsByTopic = new Map(); // topic -> Set<itemId>
    this.topicEvents = []; // { topic, timestamp, weight } for trending velocity

    this.feedCache = new LruCache({ maxSize: 10_000, ttlMs: 25_000 });
    this.interestCache = new LruCache({ maxSize: 20_000, ttlMs: 60_000 });

    if (this.dataFile) {
      this._loadSnapshot();
    }
  }

  upsertUser(user) {
    const id = String(user.id || '').trim();
    if (!id) throw new Error('user.id is required');
    const prev = this.users.get(id) || {};
    const merged = {
      id,
      username: user.username || prev.username || id,
      fullName: user.fullName || prev.fullName || id,
      interests: Array.isArray(user.interests) ? user.interests : (prev.interests || []),
      educationalSubjects: Array.isArray(user.educationalSubjects)
        ? user.educationalSubjects
        : (prev.educationalSubjects || []),
      isVerified: Boolean(user.isVerified ?? prev.isVerified),
      isEducator: Boolean(user.isEducator ?? prev.isEducator),
      allowNsfw: Boolean(user.allowNsfw ?? prev.allowNsfw),
      reportsCount: Number(user.reportsCount ?? prev.reportsCount ?? 0),
      blocksReceivedCount: Number(user.blocksReceivedCount ?? prev.blocksReceivedCount ?? 0),
      createdAt: prev.createdAt || Number(user.createdAt || Date.now()),
    };
    this.users.set(id, merged);
    this.interestCache.invalidatePrefix(`u:${id}`);
    this.feedCache.invalidatePrefix(`f:${id}`);
    this._persistSnapshot();
    return merged;
  }

  getUser(userId) {
    return this.users.get(String(userId));
  }

  upsertItem(item) {
    const id = String(item.id || '').trim();
    if (!id) throw new Error('item.id is required');
    if (!item.authorId) throw new Error('item.authorId is required');

    const prev = this.items.get(id) || {};
    const text = item.text ?? prev.text ?? '';
    const explicitTopics = item.topics ?? prev.topics ?? [];
    const topicVector = extractTopicsFromText(text, explicitTopics);

    const record = {
      id,
      type: item.type || prev.type || 'post', // 'post' | 'reel' | 'course'
      authorId: String(item.authorId),
      text,
      topics: Object.keys(topicVector),
      topicVector,
      mediaUrls: item.mediaUrls ?? prev.mediaUrls ?? [],
      durationSeconds: Number(item.durationSeconds ?? prev.durationSeconds ?? 0),
      isEducational: Boolean(item.isEducational ?? prev.isEducational),
      educationalLevel: item.educationalLevel ?? prev.educationalLevel ?? null,
      isNsfw: Boolean(item.isNsfw ?? prev.isNsfw),
      isDeleted: Boolean(item.isDeleted ?? prev.isDeleted),
      isBlockedByAdmin: Boolean(item.isBlockedByAdmin ?? prev.isBlockedByAdmin),
      spamScore: Number(item.spamScore ?? prev.spamScore ?? 0),
      toxicityScore: Number(item.toxicityScore ?? prev.toxicityScore ?? 0),
      likesCount: Number(item.likesCount ?? prev.likesCount ?? 0),
      commentsCount: Number(item.commentsCount ?? prev.commentsCount ?? 0),
      repostsCount: Number(item.repostsCount ?? prev.repostsCount ?? 0),
      bookmarksCount: Number(item.bookmarksCount ?? prev.bookmarksCount ?? 0),
      sharesCount: Number(item.sharesCount ?? prev.sharesCount ?? 0),
      viewsCount: Number(item.viewsCount ?? prev.viewsCount ?? 0),
      totalWatchPercent: Number(prev.totalWatchPercent ?? 0),
      watchEventsCount: Number(prev.watchEventsCount ?? 0),
      replaysCount: Number(prev.replaysCount ?? 0),
      createdAt: Number(item.createdAt ?? prev.createdAt ?? Date.now()),
      expiresAt: item.expiresAt ?? prev.expiresAt ?? null,
    };

    this.items.set(id, record);
    if (!this.itemsByAuthor.has(record.authorId)) {
      this.itemsByAuthor.set(record.authorId, new Set());
    }
    this.itemsByAuthor.get(record.authorId).add(id);

    for (const topic of record.topics) {
      if (!this.itemsByTopic.has(topic)) {
        this.itemsByTopic.set(topic, new Set());
      }
      this.itemsByTopic.get(topic).add(id);
    }

    this._persistSnapshot();
    return record;
  }

  recordSignal(rawEvent) {
    const userId = String(rawEvent.userId || '').trim();
    if (!userId) throw new Error('userId is required');
    const type = normalizeSignalType(rawEvent.type);
    const timestamp = Number(rawEvent.timestamp || Date.now());
    const strength = computeSignalStrength({ ...rawEvent, type });

    const event = {
      userId,
      type,
      itemId: rawEvent.itemId ? String(rawEvent.itemId) : null,
      targetUserId: rawEvent.targetUserId ? String(rawEvent.targetUserId) : null,
      watchPercent: rawEvent.watchPercent != null ? Number(rawEvent.watchPercent) : null,
      watchSeconds: rawEvent.watchSeconds != null ? Number(rawEvent.watchSeconds) : null,
      replayed: Boolean(rawEvent.replayed),
      dwellSeconds: rawEvent.dwellSeconds != null ? Number(rawEvent.dwellSeconds) : null,
      strength,
      timestamp,
    };

    if (!this.eventsByUser.has(userId)) this.eventsByUser.set(userId, []);
    this.eventsByUser.get(userId).push(event);

    // Update social graph edges
    const targetAuthor = event.targetUserId || (event.itemId ? this.items.get(event.itemId)?.authorId : null);
    if (type === 'follow' && targetAuthor) {
      if (!this.following.has(userId)) this.following.set(userId, new Set());
      this.following.get(userId).add(targetAuthor);
      if (!this.followers.has(targetAuthor)) this.followers.set(targetAuthor, new Set());
      this.followers.get(targetAuthor).add(userId);
    } else if (type === 'unfollow' && targetAuthor) {
      this.following.get(userId)?.delete(targetAuthor);
      this.followers.get(targetAuthor)?.delete(userId);
    } else if (type === 'block' && targetAuthor) {
      if (!this.blocks.has(userId)) this.blocks.set(userId, new Set());
      this.blocks.get(userId).add(targetAuthor);
      this.following.get(userId)?.delete(targetAuthor);
      const auth = this.users.get(targetAuthor);
      if (auth) auth.blocksReceivedCount = (auth.blocksReceivedCount || 0) + 1;
    } else if (type === 'mute' && targetAuthor) {
      if (!this.mutes.has(userId)) this.mutes.set(userId, new Set());
      this.mutes.get(userId).add(targetAuthor);
    }

    if (targetAuthor && targetAuthor !== userId) {
      const edgeKey = `${userId}:${targetAuthor}`;
      const prevAff = this.interactionAffinity.get(edgeKey) || 0;
      this.interactionAffinity.set(edgeKey, prevAff + strength);
    }

    // Update item counters & negative feedback
    if (event.itemId) {
      const item = this.items.get(event.itemId);
      if (item) {
        if (type === 'like') item.likesCount++;
        else if (type === 'unlike' && item.likesCount > 0) item.likesCount--;
        else if (type === 'comment' || type === 'reply') item.commentsCount++;
        else if (type === 'repost') item.repostsCount++;
        else if (type === 'bookmark') item.bookmarksCount++;
        else if (type === 'share') item.sharesCount++;
        else if (type === 'click' || type === 'dwell') item.viewsCount++;
        else if (type === 'video_watch' || type === 'video_complete' || type === 'video_replay') {
          item.viewsCount++;
          item.watchEventsCount++;
          item.totalWatchPercent += Math.max(0, Math.min(1, Number(event.watchPercent ?? (type === 'video_watch' ? 0.5 : 1.0))));
          if (event.replayed || type === 'video_replay') item.replaysCount++;
        } else if (type === 'not_interested' || type === 'report') {
          if (!this.negativeItems.has(userId)) this.negativeItems.set(userId, new Set());
          this.negativeItems.get(userId).add(item.id);
          if (type === 'report') {
            const auth = this.users.get(item.authorId);
            if (auth) auth.reportsCount = (auth.reportsCount || 0) + 1;
          }
        }

        // Record topic velocity event for Trending
        if (strength > 0) {
          for (const topic of item.topics) {
            this.topicEvents.push({ topic, timestamp, weight: strength });
          }
          if (this.topicEvents.length > 100_000) {
            this.topicEvents = this.topicEvents.slice(-50_000);
          }
        }
      }
    }

    this.interestCache.invalidatePrefix(`u:${userId}`);
    this.feedCache.invalidatePrefix(`f:${userId}`);
    this._persistSnapshot();
    return event;
  }

  getUserInterests(userId, nowMs = Date.now()) {
    const cacheKey = `u:${userId}`;
    const cached = this.interestCache.get(cacheKey);
    if (cached) return cached;

    const user = this.users.get(userId);
    const events = this.eventsByUser.get(userId) || [];
    const vec = buildUserInterestVector(user, events, this.items, nowMs);
    this.interestCache.set(cacheKey, vec);
    return vec;
  }

  isFollowing(viewerId, authorId) {
    return this.following.get(viewerId)?.has(authorId) ?? false;
  }

  getFollowing(userId) {
    return this.following.get(userId) || new Set();
  }

  getFollowersCount(userId) {
    return this.followers.get(userId)?.size ?? 0;
  }

  getFollowingCount(userId) {
    return this.following.get(userId)?.size ?? 0;
  }

  isBlocked(viewerId, authorId) {
    return this.blocks.get(viewerId)?.has(authorId) ?? false;
  }

  isMuted(viewerId, authorId) {
    return this.mutes.get(viewerId)?.has(authorId) ?? false;
  }

  hasNegativeFeedback(viewerId, itemId) {
    return this.negativeItems.get(viewerId)?.has(itemId) ?? false;
  }

  getInteractionAffinity(viewerId, authorId) {
    return this.interactionAffinity.get(`${viewerId}:${authorId}`) || 0;
  }

  _persistSnapshot() {
    if (!this.dataFile) return;
    try {
      const dir = path.dirname(this.dataFile);
      if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
      const payload = {
        users: Array.from(this.users.values()),
        items: Array.from(this.items.values()),
        following: Array.from(this.following.entries()).map(([k, s]) => [k, Array.from(s)]),
        blocks: Array.from(this.blocks.entries()).map(([k, s]) => [k, Array.from(s)]),
        mutes: Array.from(this.mutes.entries()).map(([k, s]) => [k, Array.from(s)]),
      };
      const tmp = `${this.dataFile}.tmp`;
      fs.writeFileSync(tmp, JSON.stringify(payload), 'utf8');
      fs.renameSync(tmp, this.dataFile);
    } catch (_) {}
  }

  _loadSnapshot() {
    try {
      if (!fs.existsSync(this.dataFile)) return;
      const raw = JSON.parse(fs.readFileSync(this.dataFile, 'utf8'));
      for (const u of raw.users || []) this.users.set(u.id, u);
      for (const it of raw.items || []) {
        this.items.set(it.id, it);
        if (!this.itemsByAuthor.has(it.authorId)) this.itemsByAuthor.set(it.authorId, new Set());
        this.itemsByAuthor.get(it.authorId).add(it.id);
        for (const t of it.topics || []) {
          if (!this.itemsByTopic.has(t)) this.itemsByTopic.set(t, new Set());
          this.itemsByTopic.get(t).add(it.id);
        }
      }
      for (const [k, arr] of raw.following || []) {
        this.following.set(k, new Set(arr));
        for (const target of arr) {
          if (!this.followers.has(target)) this.followers.set(target, new Set());
          this.followers.get(target).add(k);
        }
      }
      for (const [k, arr] of raw.blocks || []) this.blocks.set(k, new Set(arr));
      for (const [k, arr] of raw.mutes || []) this.mutes.set(k, new Set(arr));
    } catch (_) {}
  }
}
