const fs = require('fs');
const path = require('path');

// Safe, zero-dependency .env loader
function loadEnv() {
  const envPath = path.join(__dirname, '..', '.env');
  if (fs.existsSync(envPath)) {
    const content = fs.readFileSync(envPath, 'utf8');
    for (const line of content.split('\n')) {
      const trimmed = line.trim();
      if (!trimmed || trimmed.startsWith('#')) continue;
      const eqIdx = trimmed.indexOf('=');
      if (eqIdx !== -1) {
        const key = trimmed.substring(0, eqIdx).trim();
        const value = trimmed.substring(eqIdx + 1).trim();
        if (process.env[key] === undefined) {
          process.env[key] = value.replace(/^["']|["']$/g, '');
        }
      }
    }
  }
}

loadEnv();

const config = {
  port: parseInt(process.env.PORT || '8080', 10),
  host: process.env.HOST || '0.0.0.0',
  nodeEnv: process.env.NODE_ENV || 'development',
  storageProvider: (process.env.STORAGE_PROVIDER || 'local').toLowerCase(),

  telegram: {
    botToken: process.env.TELEGRAM_BOT_TOKEN || '',
    apiId: process.env.TELEGRAM_API_ID || '',
    apiHash: process.env.TELEGRAM_API_HASH || '',
    channels: {
      // Legacy / Primary 1-3 channels
      images: process.env.TELEGRAM_STORAGE_CHANNEL_IMAGES || '-1003784290034',
      reels: process.env.TELEGRAM_STORAGE_CHANNEL_REELS || '-1004324693268',
      voice: process.env.TELEGRAM_STORAGE_CHANNEL_VOICE || '-1003847456153',

      // Segmented 4-41 Telegram storage channels
      voiceNotes: process.env.TG_CH_4_VOICE_NOTES || '-1005987488327',
      posts: process.env.TG_CH_5_POSTS || '-1006013741831',
      files: process.env.TG_CH_6_FILES || '-1005958775024',
      chatImages: process.env.TG_CH_7_CHAT_IMAGES || '-1005623968072',
      reelsAudio: process.env.TG_CH_8_REELS_AUDIO || '-1005879310940',
      chatVideos: process.env.TG_CH_9_CHAT_VIDEOS || '-1006030620901',
      privateMessages: process.env.TG_CH_10_PRIVATE_MESSAGES || '-1005638821293',
      channelMessages: process.env.TG_CH_11_CHANNEL_MESSAGES || '-1005780135720',
      groupMessages: process.env.TG_CH_12_GROUP_MESSAGES || '-1005616896642',
      reactions: process.env.TG_CH_13_CHAT_REACTIONS || '-1005904838037',
      views: process.env.TG_CH_14_CHANNEL_VIEWS || '-1006000233702',
      locationsGps: process.env.TG_CH_15_LOCATIONS_GPS || '-1005912249901',
      reelsComments: process.env.TG_CH_16_REELS_COMMENTS || '-1005750350995',
      postComments: process.env.TG_CH_17_POST_COMMENTS || '-1005847683603',
      savedItems: process.env.TG_CH_18_SAVED_ITEMS || '-1006096513291',
      allPrivateChats: process.env.TG_CH_19_ALL_PRIVATE_CHATS || '-1005842685746',
      allChannelsGroups: process.env.TG_CH_20_ALL_CHANNELS_GROUPS || '-1005675961478',
      stories24h: process.env.TG_CH_21_STORIES_24H || '-1005754510277',
      profileStories: process.env.TG_CH_22_PROFILE_STORIES || '-1005969116424',
      auditLogs: process.env.TG_CH_23_AUDIT_LOGS || '-1005689726538',
      registrations: process.env.TELEGRAM_STORAGE_CHANNEL_REGISTRATIONS || '-1005804984353',
      avatars: process.env.TELEGRAM_STORAGE_CHANNEL_AVATARS || '-1005751726888',
      follows: process.env.TG_CH_26_FOLLOWS || '-1005960236655',
      reelsVideos: process.env.TG_CH_27_REELS_VIDEOS || '-1005817383552',
      reelsLikesAndViews: process.env.TG_CH_28_REELS_INTERACTIONS || '-1005872537765',
      reelsCommentReactions: process.env.TG_CH_29_REELS_COMMENT_REACTIONS || '-1005925243507',
      postImages: process.env.TG_CH_30_POST_IMAGES || '-1005949845212',
      postVideos: process.env.TG_CH_31_POST_VIDEOS || '-1005904457227',
      postInteractions: process.env.TG_CH_32_POST_INTERACTIONS || '-1005917802438',
      chatContactsAndStickers: process.env.TG_CH_33_CONTACTS_STICKERS || '-1005826998712',
      channelsGroupsAdminSettings: process.env.TG_CH_34_ADMIN_SETTINGS || '-1005875833354',
      deletedAndEditedMessages: process.env.TG_CH_35_DELETED_EDITED || '-1006050050590',
      chatFoldersAndWallpapers: process.env.TG_CH_36_FOLDERS_WALLPAPERS || '-1006020739776',
      callsLog: process.env.TG_CH_37_CALLS_LOG || '-1005895990323',
      notifications: process.env.TG_CH_38_NOTIFICATIONS || '-1005960169321',
      moderationReports: process.env.TG_CH_39_MODERATION_REPORTS || '-1005639698488',
      studyAndAi: process.env.TG_CH_40_STUDY_AND_AI || '-1006071249454',
      appUpdates: process.env.TG_CH_41_APP_UPDATES || '-1005761173241',

      audio: process.env.TELEGRAM_STORAGE_CHANNEL_AUDIO || '-1005879310940',
      supergroup: process.env.TELEGRAM_COMMUNITY_SUPERGROUP_ID || '',
    },
    rateLimitOpsPerSec: parseInt(process.env.TELEGRAM_RATE_LIMIT_OPS_PER_SEC || '25', 10),
    webhookSecret: process.env.TELEGRAM_WEBHOOK_SECRET || '',
    isConfigured() {
      return Boolean(this.botToken && this.botToken.includes(':'));
    }
  },

  supabase: {
    url: process.env.SUPABASE_URL || '',
    anonKey: process.env.SUPABASE_ANON_KEY || '',
    serviceRoleKey: process.env.SUPABASE_SERVICE_ROLE_KEY || '',
  },

  agora: {
    appId: process.env.AGORA_APP_ID || '',
    appCertificate: process.env.AGORA_APP_CERTIFICATE || '',
    expirationSeconds: parseInt(process.env.AGORA_TOKEN_EXPIRATION_SECONDS || '3600', 10),
    isConfigured() {
      return Boolean(this.appId);
    }
  },

  cache: {
    dir: process.env.VERCEL
      ? path.join(require('os').tmpdir(), 'wadiq-cache')
      : path.resolve(__dirname, '..', process.env.MEDIA_CACHE_DIR || './storage/cache'),
    maxSizeMb: parseInt(process.env.MEDIA_MAX_CACHE_SIZE_MB || '500', 10),
  }
};

module.exports = config;
