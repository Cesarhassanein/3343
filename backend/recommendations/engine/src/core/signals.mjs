/**
 * User Signal Service & Unified User Actions
 * Mirrors the signal taxonomy from Twitter's RETREIVAL_SIGNALS.md:
 * - Explicit positive: like, comment, reply, repost, bookmark, share, follow
 * - Implicit positive: click, dwell, video_watch (watchPercent, completed, replayed), profile_visit
 * - Negative signals: unlike, unfollow, mute, block, not_interested, report
 */

export const SIGNAL_WEIGHTS = Object.freeze({
  // Post / Content engagements
  like: 1.5,
  comment: 4.5,
  reply: 5.0,
  repost: 4.0,
  bookmark: 5.5,
  share: 6.0,
  click: 0.8,
  dwell: 1.2,
  video_watch: 3.5,
  video_complete: 6.5,
  video_replay: 8.0,

  // Account / Graph signals
  follow: 6.0,
  profile_visit: 1.0,

  // Negative signals
  unlike: -1.5,
  unfollow: -5.0,
  mute: -12.0,
  block: -25.0,
  not_interested: -10.0,
  report: -20.0,
});

export function normalizeSignalType(type) {
  return String(type || '').trim().toLowerCase();
}

export function computeSignalStrength(event) {
  const type = normalizeSignalType(event.type);
  let base = SIGNAL_WEIGHTS[type] ?? 0;

  if (type === 'video_watch') {
    const pct = Math.max(0, Math.min(1, Number(event.watchPercent ?? 0)));
    const replayed = Boolean(event.replayed);
    base = base * (0.2 + 0.8 * pct) + (pct >= 0.9 ? 2.5 : 0) + (replayed ? 4.0 : 0);
  } else if (type === 'dwell') {
    const sec = Math.max(0, Math.min(120, Number(event.dwellSeconds ?? 0)));
    base = base * Math.min(2.0, sec / 10);
  }

  return base;
}

export function analyzeUserBehavior(events, nowMs = Date.now()) {
  const halfLifeMs = 7 * 24 * 3600 * 1000; // 7-day decay
  const counts = {};
  let positiveScore = 0;
  let negativeScore = 0;
  let totalWatchSeconds = 0;
  let videoWatchEvents = 0;
  let completedVideos = 0;

  for (const ev of events) {
    const type = normalizeSignalType(ev.type);
    counts[type] = (counts[type] || 0) + 1;

    const ageMs = Math.max(0, nowMs - Number(ev.timestamp || nowMs));
    const decay = Math.pow(0.5, ageMs / halfLifeMs);
    const strength = computeSignalStrength(ev) * decay;

    if (strength >= 0) positiveScore += strength;
    else negativeScore += Math.abs(strength);

    if (type === 'video_watch' || type === 'video_complete' || type === 'video_replay') {
      videoWatchEvents++;
      totalWatchSeconds += Number(ev.watchSeconds || 0);
      if (Number(ev.watchPercent || 0) >= 0.9 || type === 'video_complete' || type === 'video_replay') {
        completedVideos++;
      }
    }
  }

  const totalActions = events.length;
  const engagementRate = totalActions > 0 ? positiveScore / (positiveScore + negativeScore + 1) : 0;
  const videoAffinity = videoWatchEvents > 0
    ? Math.min(1, (completedVideos / videoWatchEvents) * 0.6 + (videoWatchEvents / Math.max(1, totalActions)) * 0.4)
    : 0.3;

  return {
    totalActions,
    counts,
    positiveScore: Number(positiveScore.toFixed(3)),
    negativeScore: Number(negativeScore.toFixed(3)),
    engagementHealth: Number(engagementRate.toFixed(3)),
    videoAffinity: Number(videoAffinity.toFixed(3)),
    totalWatchSeconds: Math.round(totalWatchSeconds),
  };
}
