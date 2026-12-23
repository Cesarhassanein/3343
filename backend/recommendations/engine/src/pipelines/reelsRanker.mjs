import { cosineSimilarity } from '../core/interests.mjs';
import { computeRealGraphAffinity, computeTweepCred } from '../core/graph.mjs';
import { evaluateItemVisibility } from '../core/visibilityFilter.mjs';

/**
 * Reels Recommendation Pipeline:
 * Optimized for short-form video retention: completion rate, replay rate,
 * share/bookmark velocity, audio/topic affinity, and fresh exploration.
 */
export function rankReelsFeed({
  viewerId,
  store,
  limit = 15,
  offset = 0,
  seenIds = [],
  educationalBoost = 1.2,
  nowMs = Date.now(),
}) {
  const seenSet = new Set(seenIds);
  const viewerInterests = viewerId ? store.getUserInterests(viewerId, nowMs) : {};
  const followingSet = viewerId ? store.getFollowing(viewerId) : new Set();

  const scored = [];
  for (const [, item] of store.items) {
    if (item.type !== 'reel') continue;

    const vis = evaluateItemVisibility({ viewerId, item, store, seenIds: seenSet, nowMs });
    if (vis.action === 'drop') continue;

    const avgCompletion = item.watchEventsCount > 0
      ? Math.min(1, item.totalWatchPercent / item.watchEventsCount)
      : 0.55; // neutral prior for cold-start reels
    const replayRate = item.viewsCount > 0
      ? Math.min(1, item.replaysCount / item.viewsCount)
      : 0.05;

    const engagementVelocity = Math.log1p(
      item.likesCount * 1.5 +
      item.commentsCount * 3.5 +
      item.sharesCount * 7.0 +
      item.bookmarksCount * 5.0
    );

    const topicSim = cosineSimilarity(viewerInterests, item.topicVector);
    const realGraph = viewerId ? computeRealGraphAffinity(viewerId, item.authorId, store) : 0.15;
    const authorRep = computeTweepCred(item.authorId, store);

    const ageHours = Math.max(0.1, (nowMs - item.createdAt) / 3_600_000);
    const timeDecay = 1 / Math.pow(ageHours + 3, 1.15); // reels stay fresh longer than text posts

    const retentionScore = avgCompletion * 5.0 + replayRate * 6.5;
    const eduMult = item.isEducational ? educationalBoost : 1.0;

    const rawScore =
      (retentionScore +
        engagementVelocity * 0.45 +
        topicSim * 4.5 +
        realGraph * 1.8 +
        authorRep * 1.4) *
      eduMult *
      vis.penaltyMultiplier *
      timeDecay *
      100;

    scored.push({
      item,
      rawScore,
      signals: {
        avgCompletion: Number(avgCompletion.toFixed(3)),
        replayRate: Number(replayRate.toFixed(3)),
        topicSimilarity: Number(topicSim.toFixed(4)),
        realGraph,
        authorReputation: authorRep,
        inNetwork: followingSet.has(item.authorId),
      },
    });
  }

  scored.sort((a, b) => b.rawScore - a.rawScore);

  // Author diversity so one creator doesn't flood consecutive Reels
  const authorCounts = new Map();
  const diversified = scored.map((e) => {
    const cnt = authorCounts.get(e.item.authorId) || 0;
    authorCounts.set(e.item.authorId, cnt + 1);
    return {
      ...e,
      score: Number((e.rawScore * Math.pow(0.7, cnt)).toFixed(4)),
    };
  });

  diversified.sort((a, b) => b.score - a.score);

  return {
    totalEligible: diversified.length,
    items: diversified.slice(offset, offset + limit).map((e) => ({
      ...e.item,
      score: e.score,
      explain: e.signals,
    })),
  };
}
