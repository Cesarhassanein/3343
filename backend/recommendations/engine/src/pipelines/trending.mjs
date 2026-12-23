import { evaluateItemVisibility } from '../core/visibilityFilter.mjs';

/**
 * Trending Content & Hashtags Discovery
 * Uses sliding time-window velocity + burst acceleration (recent 6h vs prior 18h baseline)
 * to surface genuinely rising hashtags, posts, and reels while filtering spam.
 */
export function discoverTrending({ store, viewerId = null, limit = 10, nowMs = Date.now() }) {
  const sixHoursMs = 6 * 3_600_000;
  const dayMs = 24 * 3_600_000;

  const recentTopicScore = new Map();
  const baselineTopicScore = new Map();

  for (const ev of store.topicEvents) {
    const age = nowMs - ev.timestamp;
    if (age < 0 || age > dayMs) continue;
    if (age <= sixHoursMs) {
      recentTopicScore.set(ev.topic, (recentTopicScore.get(ev.topic) || 0) + ev.weight);
    } else {
      baselineTopicScore.set(ev.topic, (baselineTopicScore.get(ev.topic) || 0) + ev.weight);
    }
  }

  const trendingTopics = [];
  for (const [topic, recent] of recentTopicScore) {
    const baselinePer6h = (baselineTopicScore.get(topic) || 0) / 3.0;
    const acceleration = (recent + 1) / (baselinePer6h + 1);
    const trendScore = Number((recent * Math.min(4.0, acceleration)).toFixed(3));
    trendingTopics.push({
      topic,
      recentVolume: Number(recent.toFixed(2)),
      acceleration: Number(acceleration.toFixed(2)),
      trendScore,
    });
  }
  trendingTopics.sort((a, b) => b.trendScore - a.trendScore);

  // Trending posts & reels by engagement velocity
  const trendingItems = [];
  for (const [, item] of store.items) {
    const ageHours = Math.max(0.25, (nowMs - item.createdAt) / 3_600_000);
    if (ageHours > 72) continue;

    const vis = evaluateItemVisibility({ viewerId, item, store, nowMs });
    if (vis.action === 'drop') continue;

    const raw =
      item.likesCount * 1.5 +
      item.commentsCount * 4.0 +
      item.repostsCount * 4.5 +
      item.sharesCount * 6.0 +
      item.viewsCount * 0.2;

    const velocityScore = Number(((raw / Math.pow(ageHours + 1, 1.2)) * vis.penaltyMultiplier).toFixed(4));
    if (velocityScore > 0) {
      trendingItems.push({ ...item, velocityScore });
    }
  }
  trendingItems.sort((a, b) => b.velocityScore - a.velocityScore);

  return {
    topics: trendingTopics.slice(0, limit),
    posts: trendingItems.filter((i) => i.type === 'post').slice(0, limit),
    reels: trendingItems.filter((i) => i.type === 'reel').slice(0, limit),
  };
}
