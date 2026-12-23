/**
 * RealGraph Affinity & TweepCred Author Reputation
 * - RealGraph: predicts likelihood of User A engaging with User B based on follow + interaction history.
 * - TweepCred: computes author reputation in [0, 1] using follower authority & safety penalties.
 */

export function computeRealGraphAffinity(viewerId, authorId, store) {
  if (!viewerId || !authorId) return 0;
  if (viewerId === authorId) return 1.0;

  const isFollowing = store.isFollowing(viewerId, authorId);
  const edgeScore = store.getInteractionAffinity(viewerId, authorId);

  // Sigmoid-like normalization
  const raw = (isFollowing ? 2.5 : 0) + edgeScore * 0.45;
  return Number((1 - Math.exp(-Math.max(0, raw) * 0.35)).toFixed(4));
}

export function computeTweepCred(userId, store) {
  const user = store.getUser(userId);
  if (!user) return 0.3;

  const followers = store.getFollowersCount(userId);
  const following = store.getFollowingCount(userId);
  const reports = Number(user.reportsCount || 0);
  const blocksReceived = Number(user.blocksReceivedCount || 0);

  // Ratio penalty if following >> followers (spammer heuristic from TweepCred)
  const ratio = followers / Math.max(1, following);
  const ratioScore = Math.min(1, Math.log10(1 + followers) / 3.5) * (ratio >= 0.2 ? 1.0 : 0.65);
  const verifiedBoost = user.isVerified ? 0.15 : 0;
  const educatorBoost = user.isEducator ? 0.10 : 0;
  const safetyPenalty = Math.min(0.8, reports * 0.08 + blocksReceived * 0.05);

  return Number(Math.max(0.05, Math.min(1.0, 0.25 + ratioScore * 0.65 + verifiedBoost + educatorBoost - safetyPenalty)).toFixed(4));
}
