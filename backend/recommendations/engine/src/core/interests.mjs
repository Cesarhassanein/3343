/**
 * SimClusters & Topic Social Proof Engine
 * Builds sparse topic/community interest vectors for users and items,
 * and computes cosine similarity (Representation Scorer pattern).
 */

const STOP_WORDS = new Set([
  'في', 'من', 'على', 'إلى', 'عن', 'مع', 'هذا', 'هذه', 'ذلك', 'التي', 'الذي',
  'the', 'and', 'for', 'with', 'this', 'that', 'from', 'are', 'was',
]);

export function extractTopicsFromText(text = '', explicitTopics = []) {
  const topics = new Map();

  for (const t of explicitTopics || []) {
    const clean = String(t).replace(/^#/, '').trim().toLowerCase();
    if (clean.length >= 2) topics.set(clean, (topics.get(clean) || 0) + 2.0);
  }

  // Extract #hashtags
  const hashtagMatches = String(text).matchAll(/#([\p{L}\p{N}_]+)/gu);
  for (const m of hashtagMatches) {
    const tag = m[1].toLowerCase();
    if (tag.length >= 2) topics.set(tag, (topics.get(tag) || 0) + 2.0);
  }

  // Lightweight keyword tokenization
  const tokens = String(text)
    .toLowerCase()
    .replace(/[^\p{L}\p{N}_\s]/gu, ' ')
    .split(/\s+/)
    .filter((w) => w.length >= 3 && !STOP_WORDS.has(w));

  for (const tok of tokens.slice(0, 25)) {
    topics.set(tok, (topics.get(tok) || 0) + 0.5);
  }

  return Object.fromEntries(topics);
}

export function cosineSimilarity(vecA = {}, vecB = {}) {
  let dot = 0;
  let normA = 0;
  let normB = 0;

  for (const [k, v] of Object.entries(vecA)) {
    normA += v * v;
    if (vecB[k] !== undefined) {
      dot += v * vecB[k];
    }
  }
  for (const v of Object.values(vecB)) {
    normB += v * v;
  }

  if (normA === 0 || normB === 0) return 0;
  return dot / (Math.sqrt(normA) * Math.sqrt(normB));
}

export function buildUserInterestVector(user, userEvents, itemsMap, nowMs = Date.now()) {
  const vector = {};
  const halfLifeMs = 14 * 24 * 3600 * 1000; // 14-day interest half-life

  // 1. Seed from explicit user interests / educational subjects
  for (const topic of user?.interests || []) {
    const clean = String(topic).replace(/^#/, '').trim().toLowerCase();
    if (clean) vector[clean] = (vector[clean] || 0) + 5.0;
  }
  for (const subj of user?.educationalSubjects || []) {
    const clean = String(subj).trim().toLowerCase();
    if (clean) vector[clean] = (vector[clean] || 0) + 6.0;
  }

  // 2. Accumulate from historical interactions
  for (const ev of userEvents) {
    const item = itemsMap.get(ev.itemId);
    if (!item || !item.topicVector) continue;

    const ageMs = Math.max(0, nowMs - Number(ev.timestamp || nowMs));
    const decay = Math.pow(0.5, ageMs / halfLifeMs);
    const weight = Number(ev.strength ?? 1.0) * decay;

    for (const [topic, tWeight] of Object.entries(item.topicVector)) {
      const next = (vector[topic] || 0) + weight * tWeight;
      if (next > 0.05) {
        vector[topic] = next;
      } else {
        delete vector[topic];
      }
    }
  }

  // Keep top 40 sparse interest dimensions (SimClusters sparsity)
  const sorted = Object.entries(vector)
    .sort((a, b) => b[1] - a[1])
    .slice(0, 40);

  return Object.fromEntries(sorted.map(([k, v]) => [k, Number(v.toFixed(4))]));
}
