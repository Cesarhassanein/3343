import { cosineSimilarity, extractTopicsFromText } from '../core/interests.mjs';
import { computeTweepCred } from '../core/graph.mjs';

/**
 * Follow Recommendations Service (FRS) - "Who to Follow"
 * Mirrors Twitter's FRS pipeline:
 * 1. Candidate Sourcing: 2-hop Friends-of-Friends (GraphJet/SALSA style) + SimClusters Interest Match + High-TweepCred Creators
 * 2. Filtering: exclude self, already-following, blocked, muted
 * 3. Ranking & Social Proof Transformation ("يتابعه X من أصدقائك")
 */
export function suggestAccounts({ viewerId, store, limit = 10, nowMs = Date.now() }) {
  const viewerFollowing = store.getFollowing(viewerId);
  const viewerInterests = store.getUserInterests(viewerId, nowMs);

  // 2-hop friends-of-friends social proof counter
  const mutualFollowers = new Map(); // candidateId -> Set<friendId>
  for (const friendId of viewerFollowing) {
    const friendFollows = store.getFollowing(friendId);
    for (const candidateId of friendFollows) {
      if (candidateId === viewerId || viewerFollowing.has(candidateId)) continue;
      if (!mutualFollowers.has(candidateId)) mutualFollowers.set(candidateId, new Set());
      mutualFollowers.get(candidateId).add(friendId);
    }
  }

  const candidates = [];
  for (const [candidateId, user] of store.users) {
    if (candidateId === viewerId) continue;
    if (viewerFollowing.has(candidateId)) continue;
    if (store.isBlocked(viewerId, candidateId) || store.isMuted(viewerId, candidateId)) continue;

    const mutuals = mutualFollowers.get(candidateId);
    const mutualCount = mutuals ? mutuals.size : 0;

    // Build candidate topic vector from profile interests + their published items
    const candidateTopics = extractTopicsFromText('', [...(user.interests || []), ...(user.educationalSubjects || [])]);
    const candidateItems = store.itemsByAuthor.get(candidateId) || new Set();
    for (const itemId of candidateItems) {
      const it = store.items.get(itemId);
      if (it?.topicVector) {
        for (const [t, w] of Object.entries(it.topicVector)) {
          candidateTopics[t] = (candidateTopics[t] || 0) + w * 0.25;
        }
      }
    }

    const interestSim = cosineSimilarity(viewerInterests, candidateTopics);
    const tweepCred = computeTweepCred(candidateId, store);
    const followerScore = Math.min(1, Math.log10(1 + store.getFollowersCount(candidateId)) / 3.0);

    const score = Number(
      (
        mutualCount * 2.8 +
        interestSim * 5.0 +
        tweepCred * 2.2 +
        followerScore * 1.2 +
        (user.isEducator ? 0.8 : 0)
      ).toFixed(4)
    );

    const mutualSample = mutuals ? Array.from(mutuals).slice(0, 2) : [];
    const socialProof = mutualCount > 0
      ? `يتابعه ${mutualSample.map((id) => `@${store.getUser(id)?.username || id}`).join(' و')}${mutualCount > 2 ? ` و${mutualCount - 2} آخرون` : ''}`
      : (interestSim > 0.25 ? 'مقترح بناءً على اهتماماتك' : 'حساب بارز في ودق');

    candidates.push({
      id: user.id,
      username: user.username,
      fullName: user.fullName,
      isVerified: user.isVerified,
      isEducator: user.isEducator,
      followersCount: store.getFollowersCount(candidateId),
      score,
      socialProof,
      signals: {
        mutualFriendsCount: mutualCount,
        interestSimilarity: Number(interestSim.toFixed(4)),
        tweepCred,
      },
    });
  }

  candidates.sort((a, b) => b.score - a.score);
  return candidates.slice(0, limit);
}
