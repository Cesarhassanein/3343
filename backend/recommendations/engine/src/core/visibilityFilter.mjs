/**
 * Visibility Filtering Library (inspired by Twitter's visibilitylib & trust_and_safety_models)
 * Enforces hard drops (blocks, mutes, spam, NSFW, not_interested, seen)
 * and soft downranking (toxicity, clickbait, author repetition).
 */

const SPAM_PATTERNS = [
  /ربح\s+مضمون/i,
  /اضغط\s+على\s+الرابط\s+فوراً/i,
  /free\s+crypto|airdrop\s+claim/i,
  /(http:\/\/|https:\/\/)\S+.*\1/i,
];

export function evaluateItemVisibility({ viewerId, item, store, seenIds = new Set(), nowMs = Date.now() }) {
  if (!item) return { action: 'drop', reason: 'missing_item' };

  // 1. Expired content
  if (item.expiresAt && Number(item.expiresAt) < nowMs) {
    return { action: 'drop', reason: 'expired' };
  }

  // 2. Hard safety flags
  if (item.isDeleted || item.isBlockedByAdmin) {
    return { action: 'drop', reason: 'admin_removed' };
  }
  if (item.isNsfw && !store.getUser(viewerId)?.allowNsfw) {
    return { action: 'drop', reason: 'nsfw_filtered' };
  }
  if (Number(item.spamScore || 0) >= 0.8 || Number(item.toxicityScore || 0) >= 0.85) {
    return { action: 'drop', reason: 'safety_threshold' };
  }

  // 3. Viewer-specific relationships (block, mute, not_interested, seen)
  if (viewerId) {
    if (store.isBlocked(viewerId, item.authorId)) {
      return { action: 'drop', reason: 'author_blocked' };
    }
    if (store.isMuted(viewerId, item.authorId)) {
      return { action: 'drop', reason: 'author_muted' };
    }
    if (store.hasNegativeFeedback(viewerId, item.id)) {
      return { action: 'drop', reason: 'not_interested_or_reported' };
    }
    if (seenIds.has(item.id)) {
      return { action: 'drop', reason: 'already_seen' };
    }
  }

  // 4. Heuristic spam pattern detection
  const text = String(item.text || '');
  for (const rx of SPAM_PATTERNS) {
    if (rx.test(text)) {
      return { action: 'drop', reason: 'spam_pattern' };
    }
  }

  // 5. Soft downrank multiplier for borderline quality
  let penaltyMultiplier = 1.0;
  if (Number(item.spamScore || 0) >= 0.4) penaltyMultiplier *= 0.45;
  if (Number(item.toxicityScore || 0) >= 0.5) penaltyMultiplier *= 0.4;
  if (text.length > 0 && text.length < 4 && (!item.mediaUrls || item.mediaUrls.length === 0)) {
    penaltyMultiplier *= 0.7;
  }

  return { action: 'allow', penaltyMultiplier };
}
