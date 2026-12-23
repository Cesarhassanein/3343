import { RecommendationStore } from './storage/store.mjs';
import { analyzeUserBehavior } from './core/signals.mjs';
import { computeTweepCred } from './core/graph.mjs';
import { rankPostsFeed } from './pipelines/postsRanker.mjs';
import { rankReelsFeed } from './pipelines/reelsRanker.mjs';
import { suggestAccounts } from './pipelines/whoToFollow.mjs';
import { discoverTrending } from './pipelines/trending.mjs';

export class WadiqRecommendationEngine {
  constructor({ dataFile = null } = {}) {
    this.store = new RecommendationStore({ dataFile });
  }

  upsertUser(user) {
    return this.store.upsertUser(user);
  }

  upsertItem(item) {
    return this.store.upsertItem(item);
  }

  recordSignal(event) {
    return this.store.recordSignal(event);
  }

  getPostsFeed({ viewerId, limit = 20, offset = 0, seenIds = [], educationalBoost = 1.25, nowMs = Date.now() }) {
    const cacheKey = `f:${viewerId}:posts:${limit}:${offset}:${seenIds.length}:${educationalBoost}`;
    if (seenIds.length === 0) {
      const cached = this.store.feedCache.get(cacheKey);
      if (cached) return { ...cached, cacheHit: true };
    }
    const result = rankPostsFeed({
      viewerId,
      store: this.store,
      limit,
      offset,
      seenIds,
      educationalBoost,
      nowMs,
    });
    if (seenIds.length === 0) {
      this.store.feedCache.set(cacheKey, result);
    }
    return { ...result, cacheHit: false };
  }

  getReelsFeed({ viewerId, limit = 15, offset = 0, seenIds = [], educationalBoost = 1.2, nowMs = Date.now() }) {
    return rankReelsFeed({
      viewerId,
      store: this.store,
      limit,
      offset,
      seenIds,
      educationalBoost,
      nowMs,
    });
  }

  getAccountSuggestions({ viewerId, limit = 10, nowMs = Date.now() }) {
    return suggestAccounts({
      viewerId,
      store: this.store,
      limit,
      nowMs,
    });
  }

  getUserAnalytics(userId, nowMs = Date.now()) {
    const user = this.store.getUser(userId);
    const interests = this.store.getUserInterests(userId, nowMs);
    const events = this.store.eventsByUser.get(userId) || [];
    const behavior = analyzeUserBehavior(events, nowMs);
    const tweepCred = computeTweepCred(userId, this.store);

    return {
      userId,
      exists: Boolean(user),
      tweepCred,
      followersCount: this.store.getFollowersCount(userId),
      followingCount: this.store.getFollowingCount(userId),
      topInterests: Object.entries(interests).map(([topic, score]) => ({ topic, score })),
      behavior,
    };
  }

  getTrending({ viewerId = null, limit = 10, nowMs = Date.now() } = {}) {
    return discoverTrending({
      store: this.store,
      viewerId,
      limit,
      nowMs,
    });
  }

  getStats() {
    return {
      usersCount: this.store.users.size,
      itemsCount: this.store.items.size,
      topicEventsCount: this.store.topicEvents.length,
    };
  }
}
