import { cosineSimilarity } from '../core/interests.mjs';
import { computeRealGraphAffinity, computeTweepCred } from '../core/graph.mjs';
import { evaluateItemVisibility } from '../core/visibilityFilter.mjs';

/**
 * Home-Mixer style 3-Stage Posts Ranking Pipeline:
 * 1. Candidate Sourcing (In-Network + Out-of-Network via SimClusters topics & 2-hop graph)
 * 2. Heavy Ranking (Engagement velocity + RealGraph + Topic Cosine + TweepCred + Educational Boost * Time Decay)
 * 3. Visibility Filtering + Author Diversity + In/Out-of-Network Mixing
 */
export function rankPostsFeed({
  viewerId,
  store,
  limit = 20,
  offset = 0,
  seenIds = [],
  educationalBoost = 1.25,
  nowMs = Date.now(),
}) {
  const seenSet = new Set(seenIds);
  const viewerInterests = viewerId ? store.getUserInterests(viewerId, nowMs) : {};
  const followingSet = viewerId ? store.getFollowing(viewerId) : new Set();

  // Stage 1: Candidate Generation (limit pool to ~600 candidates for sub-10ms ranking)
  const candidateIds = new Set();

  // 1a. In-Network candidates (from followed accounts)
  for (const authorId of followingSet) {
    const authorItems = store.itemsByAuthor.get(authorId);
    if (authorItems) {
      for (const id of authorItems) {
        const it = store.items.get(id);
        if (it && it.type === 'post') candidateIds.add(id);
      }
    }
  }

  // 1b. Out-of-Network via SimClusters interest topics
  for (const topic of Object.keys(viewerInterests)) {
    const topicItems = store.itemsByTopic.get(topic);
    if (topicItems) {
      for (const id of topicItems) {
        const it = store.items.get(id);
        if (it && it.type === 'post') candidateIds.add(id);
      }
    }
  }

  // 1c. Fallback/Exploration recent posts if candidate pool is small
  if (candidateIds.size < 150) {
    for (const [id, it] of store.items) {
      if (it.type === 'post') candidateIds.add(id);
      if (candidateIds.size >= 400) break;
    }
  }

  // Stage 2: Feature Hydration, Visibility Filtering & Heavy Ranking
  const scored = [];
  for (const id of candidateIds) {
    const item = store.items.get(id);
    const vis = evaluateItemVisibility({ viewerId, item, store, seenIds: seenSet, nowMs });
    if (vis.action === 'drop') continue;

    const inNetwork = followingSet.has(item.authorId);
    const realGraph = viewerId ? computeRealGraphAffinity(viewerId, item.authorId, store) : 0.2;
    const topicSim = cosineSimilarity(viewerInterests, item.topicVector);
    const authorRep = computeTweepCred(item.authorId, store);

    // Weighted Engagement Signal Score (inspired by Twitter's Heavy Ranker)
    const engagementRaw =
      item.likesCount * 1.5 +
      item.commentsCount * 4.5 +
      item.repostsCount * 4.0 +
      item.bookmarksCount * 5.5 +
      item.sharesCount * 6.0;
    const engagementScore = Math.log1p(engagementRaw);

    // Time decay (Gravity = 1.5, half-life ~18h)
    const ageHours = Math.max(0.1, (nowMs - item.createdAt) / 3_600_000);
    const timeDecay = 1 / Math.pow(ageHours + 2, 1.35);

    const eduMultiplier = item.isEducational ? educationalBoost : 1.0;
    const networkBoost = inNetwork ? 1.35 : 1.0;

    const baseScore =
      (engagementScore * 0.35 +
        realGraph * 3.2 +
        topicSim * 4.0 +
        authorRep * 1.8 +
        0.5) *
      networkBoost *
      eduMultiplier *
      vis.penaltyMultiplier;

    const finalScore = baseScore * timeDecay * 100;

    scored.push({
      item,
      inNetwork,
      rawScore: finalScore,
      signals: {
        engagementScore: Number(engagementScore.toFixed(3)),
        realGraph,
        topicSimilarity: Number(topicSim.toFixed(4)),
        authorReputation: authorRep,
        timeDecay: Number(timeDecay.toFixed(4)),
        educationalBoost: eduMultiplier,
      },
    });
  }

  // Sort by rawScore descending
  scored.sort((a, b) => b.rawScore - a.rawScore);

  // Stage 3: Author Diversity Heuristic (diminishing returns for repeated authors)
  const authorCounts = new Map();
  const diversified = scored.map((entry) => {
    const count = authorCounts.get(entry.item.authorId) || 0;
    authorCounts.set(entry.item.authorId, count + 1);
    const diversityFactor = Math.pow(0.65, count);
    return {
      ...entry,
      score: Number((entry.rawScore * diversityFactor).toFixed(4)),
    };
  });

  diversified.sort((a, b) => b.score - a.score);

  const page = diversified.slice(offset, offset + limit).map((e) => ({
    ...e.item,
    score: e.score,
    inNetwork: e.inNetwork,
    explain: e.signals,
  }));

  return {
    totalCandidates: candidateIds.size,
    totalEligible: diversified.length,
    items: page,
  };
}
