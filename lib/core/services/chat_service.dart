import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_config.dart';
import 'auth_service.dart';
import 'notification_service.dart';
import 'wadiq_api_service.dart';
import '../utils/web_platform_helper.dart';

enum MessageStatus { sending, sent, delivered, read, failed }

class TelegramStorageChannels {
  // Legacy / Primary 1-3 channels
  static const String legacyImages = "1_legacy_images";
  static const String legacyReels = "2_legacy_reels";
  static const String legacyVoice = "3_legacy_voice";

  // Segmented 4-41 Telegram storage channels
  static const String voiceNotes = "voiceNotes";
  static const String posts = "posts";
  static const String files = "files";
  static const String chatImages = "chatImages";
  static const String reelsAudio = "reelsAudio";
  static const String chatVideos = "chatVideos";
  static const String privateMessages = "privateMessages";
  static const String channelMessages = "channelMessages";
  static const String groupMessages = "groupMessages";
  static const String reactions = "reactions";
  static const String views = "views";
  static const String locationsGps = "locationsGps";
  static const String reelsComments = "reelsComments";
  static const String postComments = "postComments";
  static const String savedItems = "savedItems";
  static const String allPrivateChats = "allPrivateChats";
  static const String allChannelsGroups = "allChannelsGroups";
  static const String stories24h = "stories24h";
  static const String profileStories = "profileStories";
  static const String auditLogs = "auditLogs";
  static const String registrations = "registrations";
  static const String avatars = "avatars";
  static const String follows = "follows";
  static const String reelsVideos = "reelsVideos";
  static const String reelsLikesAndViews = "reelsLikesAndViews";
  static const String reelsCommentReactions = "reelsCommentReactions";
  static const String postImages = "postImages";
  static const String postVideos = "postVideos";
  static const String postInteractions = "postInteractions";
  static const String chatContactsAndStickers = "chatContactsAndStickers";
  static const String channelsGroupsAdminSettings = "channelsGroupsAdminSettings";
  static const String deletedAndEditedMessages = "deletedAndEditedMessages";
  static const String chatFoldersAndWallpapers = "chatFoldersAndWallpapers";
  static const String callsLog = "callsLog";
  static const String notifications = "notifications";
  static const String moderationReports = "moderationReports";
  static const String studyAndAi = "studyAndAi";
  static const String appUpdates = "appUpdates";

  static final Map<String, String> channelIds = {
    legacyImages: "-1003784290034",
    legacyReels: "-1004324693268",
    legacyVoice: "-1003847456153",
    voiceNotes: "-1005987488327",
    posts: "-1006013741831",
    files: "-1005958775024",
    chatImages: "-1005623968072",
    reelsAudio: "-1005879310940",
    chatVideos: "-1006030620901",
    privateMessages: "-1005638821293",
    channelMessages: "-1005780135720",
    groupMessages: "-1005616896642",
    reactions: "-1005904838037",
    views: "-1006000233702",
    locationsGps: "-1005912249901",
    reelsComments: "-1005750350995",
    postComments: "-1005847683603",
    savedItems: "-1006096513291",
    allPrivateChats: "-1005842685746",
    allChannelsGroups: "-1005675961478",
    stories24h: "-1005754510277",
    profileStories: "-1005969116424",
    auditLogs: "-1005689726538",
    registrations: "-1005804984353",
    avatars: "-1005751726888",
    follows: "-1005960236655",
    reelsVideos: "-1005817383552",
    reelsLikesAndViews: "-1005872537765",
    reelsCommentReactions: "-1005925243507",
    postImages: "-1005949845212",
    postVideos: "-1005904457227",
    postInteractions: "-1005917802438",
    chatContactsAndStickers: "-1005826998712",
    channelsGroupsAdminSettings: "-1005875833354",
    deletedAndEditedMessages: "-1006050050590",
    chatFoldersAndWallpapers: "-1006020739776",
    callsLog: "-1005895990323",
    notifications: "-1005960169321",
    moderationReports: "-1005639698488",
    studyAndAi: "-1006071249454",
    appUpdates: "-1005761173241",
  };

  static String getChannelId(String channelKey) => channelIds[channelKey] ?? '';

  static void setChannelId(String channelKey, String id) {
    channelIds[channelKey] = id;
  }
}

class MessageModel {
  final String id;
  final String conversationId;
  final String senderUsername;
  final String? recipientUsername;
  final String content;
  final bool isVoice;
  final String? voiceDuration;
  final String? mediaUrl;
  final String? mediaType; // 'image', 'file', 'voice'
  final List<String> reactions;
  final bool isMe;
  final String time;
  final MessageStatus status;
  final DateTime createdAt;
  final String? replyToId;
  final String? replyToSender;
  final String? replyToSnippet;
  final bool isForwarded;

  const MessageModel({
    required this.id,
    required this.conversationId,
    required this.senderUsername,
    this.recipientUsername,
    required this.content,
    this.isVoice = false,
    this.voiceDuration,
    this.mediaUrl,
    this.mediaType,
    this.reactions = const [],
    required this.isMe,
    required this.time,
    this.status = MessageStatus.sent,
    required this.createdAt,
    this.replyToId,
    this.replyToSender,
    this.replyToSnippet,
    this.isForwarded = false,
  });

  MessageModel copyWith({
    String? id,
    String? conversationId,
    String? senderUsername,
    String? recipientUsername,
    String? content,
    bool? isVoice,
    String? voiceDuration,
    String? mediaUrl,
    String? mediaType,
    List<String>? reactions,
    bool? isMe,
    String? time,
    MessageStatus? status,
    DateTime? createdAt,
    String? replyToId,
    String? replyToSender,
    String? replyToSnippet,
    bool? isForwarded,
  }) {
    return MessageModel(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      senderUsername: senderUsername ?? this.senderUsername,
      recipientUsername: recipientUsername ?? this.recipientUsername,
      content: content ?? this.content,
      isVoice: isVoice ?? this.isVoice,
      voiceDuration: voiceDuration ?? this.voiceDuration,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      mediaType: mediaType ?? this.mediaType,
      reactions: reactions ?? this.reactions,
      isMe: isMe ?? this.isMe,
      time: time ?? this.time,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      replyToId: replyToId ?? this.replyToId,
      replyToSender: replyToSender ?? this.replyToSender,
      replyToSnippet: replyToSnippet ?? this.replyToSnippet,
      isForwarded: isForwarded ?? this.isForwarded,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'conversation_id': conversationId,
      'sender_username': senderUsername,
      'recipient_username': recipientUsername,
      'content': content,
      'is_voice': isVoice,
      'voice_duration': voiceDuration,
      'media_url': mediaUrl,
      'media_type': mediaType,
      'reactions': reactions,
      'time': time,
      'status': status.name,
      'created_at': createdAt.toIso8601String(),
      'reply_to_id': replyToId,
      'reply_to_sender': replyToSender,
      'reply_to_snippet': replyToSnippet,
      'is_forwarded': isForwarded,
    };
  }

  factory MessageModel.fromMap(Map<String, dynamic> map, String currentUsername) {
    final sender = (map['sender_username'] ?? map['sender_id'] ?? '').toString();
    final createdAt = DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now();
    String content = map['content']?.toString() ?? '';
    String? mediaUrl = map['media_url']?.toString();

    // Parse embedded voice or media tag if media_url column is empty in table
    if ((mediaUrl == null || mediaUrl.isEmpty) && content.contains('[VOICE: ')) {
      final match = RegExp(r'\[VOICE:\s*([^\]]+)\]').firstMatch(content);
      if (match != null) {
        mediaUrl = match.group(1)?.trim();
        content = content.replaceAll(match.group(0)!, '').trim();
      }
    }
    if ((mediaUrl == null || mediaUrl.isEmpty) && content.contains('[MEDIA: ')) {
      final match = RegExp(r'\[MEDIA:\s*([^\]]+)\]').firstMatch(content);
      if (match != null) {
        mediaUrl = match.group(1)?.trim();
        content = content.replaceAll(match.group(0)!, '').trim();
      }
    }

    final rawIsVoice = map['is_voice'] == true ||
        map['media_type']?.toString() == 'voice' ||
        content.startsWith('تسجيل صوتي') ||
        (map['content']?.toString().contains('[VOICE: ') == true);
    final hasValidMedia = mediaUrl != null && mediaUrl.isNotEmpty;
    final isVoice = rawIsVoice && (hasValidMedia || map['voice_duration'] != null);

    String? voiceDuration = map['voice_duration']?.toString();
    if (voiceDuration == null && isVoice) {
      final seconds = (map['voice_duration_seconds'] as num?)?.toInt() ?? 0;
      final mins = seconds ~/ 60;
      final remSecs = seconds % 60;
      voiceDuration = '$mins:${remSecs.toString().padLeft(2, '0')}';
    }

    final reactionsList = (map['reactions'] as List<dynamic>? ?? []).map((e) => e.toString()).toList();
    final isMe = sender.replaceAll('@', '').trim().toLowerCase() ==
        currentUsername.replaceAll('@', '').trim().toLowerCase();

    MessageStatus stat = MessageStatus.read;
    final rawStatus = map['status']?.toString();
    if (rawStatus == 'sending') {
      stat = MessageStatus.sending;
    } else if (rawStatus == 'sent') {
      stat = MessageStatus.sent;
    } else if (rawStatus == 'delivered') {
      stat = MessageStatus.delivered;
    } else if (rawStatus == 'read') {
      stat = MessageStatus.read;
    }

    return MessageModel(
      id: map['id']?.toString() ?? '',
      conversationId: map['conversation_id']?.toString() ?? '',
      senderUsername: sender,
      recipientUsername: map['recipient_username']?.toString(),
      content: content,
      isVoice: isVoice,
      voiceDuration: voiceDuration,
      mediaUrl: mediaUrl,
      mediaType: map['media_type']?.toString(),
      reactions: reactionsList,
      isMe: isMe,
      time: map['time']?.toString() ?? '${createdAt.hour}:${createdAt.minute.toString().padLeft(2, '0')}',
      status: stat,
      createdAt: createdAt,
      replyToId: map['reply_to_id']?.toString(),
      replyToSender: map['reply_to_sender']?.toString(),
      replyToSnippet: map['reply_to_snippet']?.toString(),
      isForwarded: map['is_forwarded'] == true,
    );
  }
}

class ConversationSummary {
  final String id;
  String name;
  String username;
  String lastMessage;
  String time;
  final bool isChannel;
  final bool isGroup;
  String ownerUsername;
  List<String> adminUsernames;
  List<String> memberUsernames;
  List<String> bannedUsernames;
  List<String> restrictedUsernames;
  String? avatarUrl;
  String? description;
  bool isMuted;
  int unreadCount;
  bool isPublic;
  bool welcomeEnabled;
  String? welcomeMessage;
  bool reactionsEnabled;
  String? linkedGroupId;
  String? linkedGroupName;
  int slowModeSeconds;
  bool allowMedia;
  bool allowLinks;
  String? pinnedMessageId;
  String? pinnedMessageText;
  int disappearingSeconds;
  List<Map<String, dynamic>> inviteLinks;
  List<String> topics;

  ConversationSummary({
    required this.id,
    required this.name,
    required this.username,
    required this.lastMessage,
    required this.time,
    this.isChannel = false,
    this.isGroup = false,
    String? ownerUsername,
    List<String>? adminUsernames,
    List<String>? memberUsernames,
    List<String>? bannedUsernames,
    List<String>? restrictedUsernames,
    this.avatarUrl,
    this.description,
    this.isMuted = false,
    this.unreadCount = 0,
    this.isPublic = true,
    this.welcomeEnabled = false,
    this.welcomeMessage,
    this.reactionsEnabled = true,
    this.linkedGroupId,
    this.linkedGroupName,
    this.slowModeSeconds = 0,
    this.allowMedia = true,
    this.allowLinks = true,
    this.pinnedMessageId,
    this.pinnedMessageText,
    this.disappearingSeconds = 0,
    List<Map<String, dynamic>>? inviteLinks,
    List<String>? topics,
  })  : ownerUsername = ownerUsername ?? username,
        adminUsernames = adminUsernames ?? [],
        memberUsernames = memberUsernames ?? [],
        bannedUsernames = bannedUsernames ?? [],
        restrictedUsernames = restrictedUsernames ?? [],
        inviteLinks = inviteLinks ?? [],
        topics = topics ?? [];

  bool canUserPost(String currentUsername) {
    if (!isChannel) return true; // Direct & Groups allow members to post
    final clean = currentUsername.replaceAll('@', '').trim().toLowerCase();
    if (ownerUsername.toLowerCase() == clean) return true;
    return adminUsernames.map((u) => u.toLowerCase()).contains(clean);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'username': username,
      'last_message': lastMessage,
      'time': time,
      'is_channel': isChannel,
      'is_group': isGroup,
      'owner_username': ownerUsername,
      'admin_usernames': adminUsernames,
      'member_usernames': memberUsernames,
      'banned_usernames': bannedUsernames,
      'restricted_usernames': restrictedUsernames,
      'avatar_url': avatarUrl,
      'description': description,
      'is_muted': isMuted,
      'unread_count': unreadCount,
      'is_public': isPublic,
      'welcome_enabled': welcomeEnabled,
      'welcome_message': welcomeMessage,
      'reactions_enabled': reactionsEnabled,
      'linked_group_id': linkedGroupId,
      'linked_group_name': linkedGroupName,
      'slow_mode_seconds': slowModeSeconds,
      'allow_media': allowMedia,
      'allow_links': allowLinks,
      'pinned_message_id': pinnedMessageId,
      'pinned_message_text': pinnedMessageText,
      'disappearing_seconds': disappearingSeconds,
      'invite_links': inviteLinks,
      'topics': topics,
    };
  }

  factory ConversationSummary.fromMap(Map<String, dynamic> map) {
    return ConversationSummary(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      username: map['username']?.toString() ?? '',
      lastMessage: map['last_message']?.toString() ?? '',
      time: map['time']?.toString() ?? '',
      isChannel: map['is_channel'] == true,
      isGroup: map['is_group'] == true,
      ownerUsername: map['owner_username']?.toString(),
      adminUsernames: (map['admin_usernames'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      memberUsernames: (map['member_usernames'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      bannedUsernames: (map['banned_usernames'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      restrictedUsernames: (map['restricted_usernames'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      avatarUrl: map['avatar_url']?.toString(),
      description: map['description']?.toString(),
      isMuted: map['is_muted'] == true,
      unreadCount: (map['unread_count'] as num?)?.toInt() ?? 0,
      isPublic: map['is_public'] != false,
      welcomeEnabled: map['welcome_enabled'] == true,
      welcomeMessage: map['welcome_message']?.toString(),
      reactionsEnabled: map['reactions_enabled'] != false,
      linkedGroupId: map['linked_group_id']?.toString(),
      linkedGroupName: map['linked_group_name']?.toString(),
      slowModeSeconds: (map['slow_mode_seconds'] as num?)?.toInt() ?? 0,
      allowMedia: map['allow_media'] != false,
      allowLinks: map['allow_links'] != false,
      pinnedMessageId: map['pinned_message_id']?.toString(),
      pinnedMessageText: map['pinned_message_text']?.toString(),
      disappearingSeconds: (map['disappearing_seconds'] as num?)?.toInt() ?? 0,
      inviteLinks: (map['invite_links'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      topics: (map['topics'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
    );
  }
}

class ChatService {
  ChatService._() {
    _initLocalCache();
  }
  static final ChatService instance = ChatService._();

  RealtimeChannel? _activeChannel;
  Timer? _syncTimer;
  final List<ConversationSummary> _conversations = [];
  final Map<String, List<MessageModel>> _messagesByConv = {};
  bool _isCacheLoaded = false;
  String _loadedUserKey = '';

  List<ConversationSummary> get activeConversations => List.unmodifiable(_conversations);

  static String _norm(String u) => u.replaceAll('@', '').trim().toLowerCase();

  void resetInMemoryCache() {
    unsubscribe();
    _conversations.clear();
    _messagesByConv.clear();
    _isCacheLoaded = false;
    _loadedUserKey = '';
  }

  static String directConvId(String userA, String userB) {
    final cleanA = _norm(userA);
    final cleanB = _norm(userB);
    final list = [cleanA, cleanB]..sort();
    return 'direct_${list[0]}_${list[1]}';
  }

  Future<void> _initLocalCache() async {
    final currentUser = _norm(AuthService.instance.currentUser.username);
    if (_isCacheLoaded && _loadedUserKey == currentUser) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final userKey = 'wadiq_saved_conversations_$currentUser';
      String? convsJson = prefs.getString(userKey);
      if (convsJson == null || convsJson.isEmpty) {
        convsJson = prefs.getString('wadiq_saved_conversations');
      }
      _conversations.clear();
      if (convsJson != null && convsJson.isNotEmpty) {
        final List<dynamic> list = jsonDecode(convsJson);
        for (final item in list) {
          final conv = ConversationSummary.fromMap(Map<String, dynamic>.from(item as Map));
          final convIdLower = conv.id.toLowerCase();
          final belongsToUser = conv.isChannel ||
              convIdLower.contains(currentUser) ||
              _norm(conv.ownerUsername) == currentUser ||
              _norm(conv.username) == currentUser ||
              conv.memberUsernames.any((m) => _norm(m) == currentUser);
          if (belongsToUser || currentUser.isEmpty) {
            _conversations.add(conv);
          }
        }
      }
      _isCacheLoaded = true;
      _loadedUserKey = currentUser;
    } catch (e) {
      debugPrint('Error loading cached conversations: $e');
    }
  }

  Future<void> _persistConversations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final currentUser = _norm(AuthService.instance.currentUser.username);
      final list = _conversations.map((c) => c.toMap()).toList();
      final encoded = jsonEncode(list);
      await prefs.setString('wadiq_saved_conversations', encoded);
      if (currentUser.isNotEmpty) {
        await prefs.setString('wadiq_saved_conversations_$currentUser', encoded);
      }
    } catch (e) {
      debugPrint('Error saving conversations to storage: $e');
    }
  }

  Future<void> _persistMessages(String convId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final msgs = _messagesByConv[convId] ?? [];
      final list = msgs.map((m) => m.toMap()).toList();
      await prefs.setString('wadiq_msgs_$convId', jsonEncode(list));
    } catch (e) {
      debugPrint('Error saving messages to storage: $e');
    }
  }

  Future<void> _loadMessagesFromStorage(String convId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString('wadiq_msgs_$convId');
      if (str != null && str.isNotEmpty) {
        final List<dynamic> list = jsonDecode(str);
        final currentUsername = _norm(AuthService.instance.currentUser.username);
        final loaded = list
            .map((item) => MessageModel.fromMap(Map<String, dynamic>.from(item as Map), currentUsername))
            .toList();
        _messagesByConv[convId] = loaded;
      }
    } catch (e) {
      debugPrint('Error loading messages from storage: $e');
    }
  }

  Future<ConversationSummary> createOrOpenConversationAsync({
    required String name,
    required String username,
    bool isChannel = false,
    bool isGroup = false,
    String? description,
    String? avatarUrl,
  }) async {
    createOrOpenConversation(
      name: name,
      username: username,
      isChannel: isChannel,
      isGroup: isGroup,
      description: description,
      avatarUrl: avatarUrl,
    );
    final cleanUsername = _norm(username);
    final myUsername = _norm(AuthService.instance.currentUser.username);
    final convId = isChannel
        ? 'channel_$cleanUsername'
        : isGroup
            ? 'group_$cleanUsername'
            : directConvId(myUsername, cleanUsername);
    final conv = getConversationById(convId)!;
    await WadiqApiService.instance.saveUserChatToBackend(conv.toMap());
    return conv;
  }

  Future<bool> updateConversationDetailsAsync({
    required String id,
    String? name,
    String? username,
    String? description,
    String? avatarUrl,
    List<String>? adminUsernames,
    List<String>? memberUsernames,
    List<String>? bannedUsernames,
    List<String>? restrictedUsernames,
    bool? isPublic,
    bool? welcomeEnabled,
    String? welcomeMessage,
    bool? reactionsEnabled,
    String? linkedGroupId,
    String? linkedGroupName,
    int? slowModeSeconds,
    bool? allowMedia,
    bool? allowLinks,
    int? disappearingSeconds,
    List<Map<String, dynamic>>? inviteLinks,
    List<String>? topics,
  }) async {
    final conv = getConversationById(id);
    if (conv == null) return false;
    if (name != null && name.trim().isNotEmpty) conv.name = name.trim();
    if (username != null && username.trim().isNotEmpty) conv.username = _norm(username);
    if (description != null) conv.description = description.trim();
    if (avatarUrl != null) conv.avatarUrl = avatarUrl;
    if (adminUsernames != null) conv.adminUsernames = List.from(adminUsernames);
    if (memberUsernames != null) conv.memberUsernames = List.from(memberUsernames);
    if (bannedUsernames != null) conv.bannedUsernames = List.from(bannedUsernames);
    if (restrictedUsernames != null) conv.restrictedUsernames = List.from(restrictedUsernames);
    if (isPublic != null) conv.isPublic = isPublic;
    if (welcomeEnabled != null) conv.welcomeEnabled = welcomeEnabled;
    if (welcomeMessage != null) conv.welcomeMessage = welcomeMessage;
    if (reactionsEnabled != null) conv.reactionsEnabled = reactionsEnabled;
    if (linkedGroupId != null) conv.linkedGroupId = linkedGroupId;
    if (linkedGroupName != null) conv.linkedGroupName = linkedGroupName;
    if (slowModeSeconds != null) conv.slowModeSeconds = slowModeSeconds;
    if (allowMedia != null) conv.allowMedia = allowMedia;
    if (allowLinks != null) conv.allowLinks = allowLinks;
    if (disappearingSeconds != null) conv.disappearingSeconds = disappearingSeconds;
    if (inviteLinks != null) conv.inviteLinks = List.from(inviteLinks);
    if (topics != null) conv.topics = List.from(topics);

    await _persistConversations();
    final ok = await WadiqApiService.instance.saveUserChatToBackend(conv.toMap());
    final actor = _norm(AuthService.instance.currentUser.username);
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.channelsGroupsAdminSettings,
      summary: 'تحديث إعدادات القناة/المجموعة: ${conv.name}',
      actor: actor,
      payload: conv.toMap(),
    );
    return ok;
  }

  void createOrOpenConversation({
    required String name,
    required String username,
    bool isChannel = false,
    bool isGroup = false,
    String? description,
    String? avatarUrl,
  }) {
    final cleanUsername = _norm(username);
    final myUsername = _norm(AuthService.instance.currentUser.username);
    final convId = isChannel
        ? 'channel_$cleanUsername'
        : isGroup
            ? 'group_$cleanUsername'
            : directConvId(myUsername, cleanUsername);

    ConversationSummary targetConv;
    final existingIndex = _conversations.indexWhere((c) => c.id == convId);
    if (existingIndex == -1) {
      targetConv = ConversationSummary(
        id: convId,
        name: name.trim(),
        username: cleanUsername,
        lastMessage: isChannel ? 'تم إنشاء القناة' : isGroup ? 'تم إنشاء المجموعة' : 'محادثة خاصة جديدة',
        time: 'الآن',
        isChannel: isChannel,
        isGroup: isGroup,
        ownerUsername: myUsername,
        description: description,
        avatarUrl: avatarUrl,
        memberUsernames: [myUsername, if (!isChannel && !isGroup && cleanUsername != myUsername) cleanUsername],
      );
      _conversations.insert(0, targetConv);
    } else {
      targetConv = _conversations[existingIndex];
      targetConv.name = name.trim();
      if (avatarUrl != null) targetConv.avatarUrl = avatarUrl;
      if (description != null) targetConv.description = description;
      _conversations.removeAt(existingIndex);
      _conversations.insert(0, targetConv);
    }
    _persistConversations();
    WadiqApiService.instance.saveUserChatToBackend(targetConv.toMap());
    WadiqApiService.instance.logTelegramEvent(
      channelKey: (isChannel || isGroup)
          ? TelegramStorageChannels.allChannelsGroups
          : TelegramStorageChannels.allPrivateChats,
      summary: isChannel ? 'فهرس قناة' : isGroup ? 'فهرس مجموعة' : 'فهرس محادثة خاصة',
      actor: myUsername,
      payload: targetConv.toMap(),
    );
  }

  void updateConversationDetails({
    required String id,
    String? name,
    String? description,
    String? avatarUrl,
    List<String>? adminUsernames,
    List<String>? memberUsernames,
    List<String>? bannedUsernames,
    List<String>? restrictedUsernames,
  }) {
    final conv = getConversationById(id);
    if (conv != null) {
      if (name != null && name.trim().isNotEmpty) conv.name = name.trim();
      if (description != null) conv.description = description.trim();
      if (avatarUrl != null) conv.avatarUrl = avatarUrl;
      if (adminUsernames != null) conv.adminUsernames = List.from(adminUsernames);
      if (memberUsernames != null) conv.memberUsernames = List.from(memberUsernames);
      if (bannedUsernames != null) conv.bannedUsernames = List.from(bannedUsernames);
      if (restrictedUsernames != null) conv.restrictedUsernames = List.from(restrictedUsernames);
      _archiveConversationAdminChange(conv, 'تحديث إعدادات القناة/المجموعة: ${conv.name}');
    }
  }

  void _archiveConversationAdminChange(ConversationSummary conv, String actionSummary) {
    final actor = _norm(AuthService.instance.currentUser.username);
    _persistConversations();
    WadiqApiService.instance.saveUserChatToBackend(conv.toMap());
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.channelsGroupsAdminSettings,
      summary: actionSummary,
      actor: actor,
      payload: conv.toMap(),
    );
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.auditLogs,
      summary: actionSummary,
      actor: actor,
      payload: {'id': conv.id, 'name': conv.name, 'description': conv.description},
    );
  }

  Future<List<ConversationSummary>> searchRemoteChannelsAndGroups(String query) async {
    final spaces = await WadiqApiService.instance.searchPublicSpacesFromBackend(query);
    final Map<String, ConversationSummary> combined = {};
    for (final local in searchChannelsAndGroups(query)) {
      combined[local.id] = local;
    }
    for (final raw in spaces) {
      final conv = ConversationSummary.fromMap(raw);
      if (conv.id.isNotEmpty) {
        combined[conv.id] = conv;
      }
    }
    return combined.values.toList();
  }

  Future<ConversationSummary> joinConversation(ConversationSummary conv) async {
    final myUsername = _norm(AuthService.instance.currentUser.username);
    if (!conv.memberUsernames.any((m) => _norm(m) == myUsername)) {
      conv.memberUsernames = [...conv.memberUsernames, myUsername];
    }
    final idx = _conversations.indexWhere((c) => c.id == conv.id);
    if (idx == -1) {
      _conversations.insert(0, conv);
    } else {
      _conversations[idx] = conv;
    }
    _persistConversations();
    await WadiqApiService.instance.joinChatOnBackend(
      conversationId: conv.id,
      username: myUsername,
      name: conv.name,
    );
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.allChannelsGroups,
      summary: 'انضمام إلى ${conv.isChannel ? "قناة" : "مجموعة"}: ${conv.name}',
      actor: myUsername,
      payload: {'conversationId': conv.id, 'username': myUsername},
    );
    return conv;
  }

  List<ConversationSummary> searchChannelsAndGroups(String query) {
    final clean = query.trim().toLowerCase();
    if (clean.isEmpty) return [];
    return _conversations.where((c) =>
      (c.isChannel || c.isGroup) &&
      (c.name.toLowerCase().contains(clean) || c.username.toLowerCase().contains(clean))
    ).toList();
  }

  List<MessageModel> getCachedMessages(String conversationId) =>
      List<MessageModel>.from(_messagesByConv[conversationId] ?? []);

  ConversationSummary? getConversationById(String conversationId) {
    final idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx != -1) return _conversations[idx];
    return null;
  }

  void toggleMute(String conversationId) {
    final conv = getConversationById(conversationId);
    if (conv != null) {
      conv.isMuted = !conv.isMuted;
      _persistConversations();
      WadiqApiService.instance.saveUserChatToBackend(conv.toMap());
    }
  }

  void clearHistory(String conversationId) {
    final count = _messagesByConv[conversationId]?.length ?? 0;
    _messagesByConv[conversationId]?.clear();
    _persistMessages(conversationId);
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.deletedAndEditedMessages,
      summary: 'مسح سجل محادثة ($count رسالة)',
      actor: AuthService.instance.currentUser.username,
      payload: {'conversationId': conversationId, 'deletedCount': count},
    );
  }

  void promoteMember(String conversationId, String username) {
    final conv = getConversationById(conversationId);
    if (conv != null && !conv.adminUsernames.contains(username)) {
      conv.adminUsernames.add(username);
      _archiveConversationAdminChange(conv, 'ترقية مشرف @$username في ${conv.name}');
    }
  }

  void removeMember(String conversationId, String username) {
    final conv = getConversationById(conversationId);
    if (conv != null) {
      conv.memberUsernames.remove(username);
      conv.adminUsernames.remove(username);
      if (!conv.bannedUsernames.contains(username)) {
        conv.bannedUsernames.add(username);
      }
      _archiveConversationAdminChange(conv, 'حظر عضو @$username من ${conv.name}');
    }
  }

  void restrictMember(String conversationId, String username) {
    final conv = getConversationById(conversationId);
    if (conv != null && !conv.restrictedUsernames.contains(username)) {
      conv.restrictedUsernames.add(username);
      _archiveConversationAdminChange(conv, 'تقييد عضو @$username في ${conv.name}');
    }
  }

  void unrestrictMember(String conversationId, String username) {
    final conv = getConversationById(conversationId);
    if (conv != null) {
      conv.restrictedUsernames.remove(username);
      _archiveConversationAdminChange(conv, 'فك تقييد @$username في ${conv.name}');
    }
  }

  void unbanMember(String conversationId, String username) {
    final conv = getConversationById(conversationId);
    if (conv != null) {
      conv.bannedUsernames.remove(username);
      _archiveConversationAdminChange(conv, 'فك حظر @$username في ${conv.name}');
    }
  }

  Future<List<ConversationSummary>> fetchUserConversations() async {
    await _initLocalCache();
    final currentUsername = _norm(AuthService.instance.currentUser.username);
    final client = SupabaseConfig.client;
    final Map<String, ConversationSummary> convMap = {};

    for (final c in _conversations) {
      convMap[c.id] = c;
    }

    // Also restore any persisted conversations from backend store (survives logout/browser clear)
    try {
      final backendConvs = await WadiqApiService.instance.fetchUserChatsFromBackend(currentUsername);
      for (final item in backendConvs) {
        final conv = ConversationSummary.fromMap(item);
        if (conv.id.isNotEmpty && !convMap.containsKey(conv.id)) {
          convMap[conv.id] = conv;
        }
      }
    } catch (_) {}

    // Resolve direct-chat peer perspective so recipient sees sender's username/name instead of their own
    for (final c in convMap.values) {
      if (!c.isChannel && !c.isGroup && c.id.startsWith('direct_') && currentUsername.isNotEmpty) {
        String? peer;
        final parts = c.id.substring('direct_'.length).split('_');
        for (final p in parts) {
          if (_norm(p).isNotEmpty && _norm(p) != currentUsername) {
            peer = _norm(p);
            break;
          }
        }
        if (peer == null) {
          final owner = _norm(c.ownerUsername);
          final target = _norm(c.username);
          if (owner.isNotEmpty && owner != currentUsername) {
            peer = owner;
          } else if (target.isNotEmpty && target != currentUsername) {
            peer = target;
          }
        }
        if (peer != null && peer.isNotEmpty && _norm(c.username) != peer) {
          c.username = peer;
          if (_norm(c.name) == currentUsername || c.name.isEmpty) {
            c.name = peer;
          }
        }
      }
    }

    if (client != null) {
      try {
        final res = await client
            .from('messages')
            .select('*')
            .or('sender_username.ilike.$currentUsername,recipient_username.ilike.$currentUsername')
            .order('created_at', ascending: false)
            .limit(100);

        for (final item in res as List<dynamic>) {
          final convId = item['conversation_id']?.toString() ?? '';
          if (convId.isEmpty) continue;
          if (!convMap.containsKey(convId)) {
            final sender = (item['sender_username']?.toString() ?? '').toLowerCase();
            final recipient = (item['recipient_username']?.toString() ?? '').toLowerCase();
            final otherUser = (sender == currentUsername) ? recipient : sender;
            final isChan = convId.startsWith('channel_');
            final isGrp = convId.startsWith('group_');
            final name = isChan
                ? 'قناة ${convId.replaceFirst('channel_', '')}'
                : isGrp
                    ? 'مجموعة ${convId.replaceFirst('group_', '')}'
                    : (otherUser.isNotEmpty ? otherUser : 'محادثة خاصة');

            convMap[convId] = ConversationSummary(
              id: convId,
              name: name,
              username: otherUser,
              lastMessage: item['content']?.toString() ?? '',
              time: 'مؤخراً',
              isChannel: isChan,
              isGroup: isGrp,
              ownerUsername: sender,
            );
          }
        }

        // Fetch avatars & display names for direct conversations from profiles
        final usernamesToFetch = convMap.values
            .where((c) => !c.isChannel && !c.isGroup && c.username.isNotEmpty)
            .map((c) => c.username)
            .toSet()
            .toList();

        if (usernamesToFetch.isNotEmpty) {
          try {
            final profilesRes = await client
                .from('profiles')
                .select('username, avatar_url, full_name, bio')
                .inFilter('username', usernamesToFetch);

            final Map<String, Map<String, dynamic>> profileMap = {};
            for (final p in (profilesRes as List<dynamic>)) {
              final un = p['username']?.toString().toLowerCase() ?? '';
              if (un.isNotEmpty) profileMap[un] = Map<String, dynamic>.from(p as Map);
            }

            for (final key in convMap.keys.toList()) {
              final c = convMap[key]!;
              final p = profileMap[c.username.toLowerCase()];
              if (p != null) {
                final av = p['avatar_url']?.toString();
                final fn = p['full_name']?.toString();
                c.name = (fn != null && fn.isNotEmpty && !c.isChannel && !c.isGroup) ? fn : c.name;
                if (av != null && av.isNotEmpty) c.avatarUrl = av;
                if (p['bio'] != null && p['bio'].toString().isNotEmpty) c.description = p['bio'].toString();
              }
            }
          } catch (_) {}
        }
      } catch (e) {
        debugPrint('Error fetching conversations: $e');
      }
    }

    _conversations.clear();
    _conversations.addAll(convMap.values);
    _persistConversations();
    return _conversations;
  }

  Future<List<MessageModel>> fetchMessages(String conversationId) async {
    final currentUsername = _norm(AuthService.instance.currentUser.username);
    await _loadMessagesFromStorage(conversationId);
    final client = SupabaseConfig.client;

    final Map<String, MessageModel> mergedMap = {};
    for (final localMsg in (_messagesByConv[conversationId] ?? [])) {
      mergedMap[localMsg.id] = localMsg.copyWith(
        isMe: _norm(localMsg.senderUsername) == currentUsername,
      );
    }

    // 1. Fetch & merge from Backend real-time store (guaranteed voice/media/group/channel delivery)
    try {
      final backendMsgs = await WadiqApiService.instance.fetchChatMessagesFromBackend(conversationId);
      for (final m in backendMsgs) {
        final parsed = MessageModel.fromMap(m, currentUsername);
        if (parsed.id.isNotEmpty) {
          mergedMap[parsed.id] = parsed;
        }
      }
    } catch (_) {}

    // 2. Fetch & merge from Supabase (deduplicating against matching backend msgs)
    if (client != null) {
      try {
        final res = await client
            .from('messages')
            .select('*')
            .eq('conversation_id', conversationId)
            .order('created_at', ascending: true);

        for (final item in res as List<dynamic>) {
          final parsed = MessageModel.fromMap(item as Map<String, dynamic>, currentUsername);
          final duplicateExists = mergedMap.values.any((existing) =>
              existing.id == parsed.id ||
              (_norm(existing.senderUsername) == _norm(parsed.senderUsername) &&
                  existing.content == parsed.content &&
                  existing.createdAt.difference(parsed.createdAt).inSeconds.abs() < 4));
          if (!duplicateExists && parsed.id.isNotEmpty) {
            mergedMap[parsed.id] = parsed;
          }
        }
      } catch (e) {
        debugPrint('Error fetching messages from Supabase: $e');
      }
    }

    final mergedList = mergedMap.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    if (mergedList.isNotEmpty) {
      _messagesByConv[conversationId] = mergedList;
      await _persistMessages(conversationId);
    }

    return List.from(_messagesByConv[conversationId] ?? []);
  }

  Future<bool> sendMessage({
    required String conversationId,
    required String content,
    String? recipientUsername,
    String? mediaUrl,
    String? mediaType,
    String? replyToId,
    String? replyToSender,
    String? replyToSnippet,
    bool isForwarded = false,
  }) async {
    final currentUsername = _norm(AuthService.instance.currentUser.username);
    final cleanRecipient = recipientUsername != null ? _norm(recipientUsername) : null;
    final now = DateTime.now();
    final timeStr = '${now.hour}:${now.minute.toString().padLeft(2, '0')}';

    final newMsg = MessageModel(
      id: 'msg_${now.millisecondsSinceEpoch}',
      conversationId: conversationId,
      senderUsername: currentUsername,
      recipientUsername: cleanRecipient,
      content: content.trim(),
      mediaUrl: mediaUrl,
      mediaType: mediaType,
      isMe: true,
      time: timeStr,
      status: MessageStatus.sent,
      createdAt: now,
      replyToId: replyToId,
      replyToSender: replyToSender,
      replyToSnippet: replyToSnippet,
      isForwarded: isForwarded,
    );

    _messagesByConv.putIfAbsent(conversationId, () => []).add(newMsg);
    await _persistMessages(conversationId);

    // Ensure conversation summary exists for this chat & update it
    var idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) {
      createOrOpenConversation(
        name: cleanRecipient != null && cleanRecipient.isNotEmpty ? cleanRecipient : conversationId,
        username: cleanRecipient ?? conversationId,
        isChannel: conversationId.startsWith('channel_'),
        isGroup: conversationId.startsWith('group_'),
      );
      idx = _conversations.indexWhere((c) => c.id == conversationId);
    }
    if (idx != -1) {
      final old = _conversations[idx];
      old.lastMessage = content.trim().isNotEmpty ? content.trim() : (mediaType == 'image' ? '📷 صورة' : 'مرفق');
      old.time = timeStr;
      _persistConversations();
    }
    final bool backendSaved = await WadiqApiService.instance.saveChatMessageToBackend(newMsg.toMap());
    bool supabaseSaved = false;

    if (!backendSaved) {
      final client = SupabaseConfig.client;
      if (client != null) {
        try {
          final contentToSave = (mediaUrl != null && mediaUrl.isNotEmpty)
              ? '$content [MEDIA: $mediaUrl]'
              : content.trim();

          await client.from('messages').insert({
            'conversation_id': conversationId,
            'sender_username': currentUsername,
            'recipient_username': cleanRecipient,
            'content': contentToSave,
            'created_at': now.toIso8601String(),
          });
          supabaseSaved = true;
        } catch (e) {
          debugPrint('Error saving message to Supabase: $e');
        }
      }
    }

    final listForStatus = _messagesByConv[conversationId];
    if (listForStatus != null) {
      final msgIdx = listForStatus.indexWhere((m) => m.id == newMsg.id);
      if (msgIdx != -1) {
        listForStatus[msgIdx] = listForStatus[msgIdx].copyWith(
          status: (backendSaved || supabaseSaved) ? MessageStatus.delivered : MessageStatus.failed,
        );
        await _persistMessages(conversationId);
      }
    }
    if (!backendSaved && !supabaseSaved) {
      return false;
    }

    if (cleanRecipient != null && cleanRecipient.isNotEmpty) {
      NotificationService.instance.sendNotificationToUser(
        targetUsername: cleanRecipient,
        type: 'comment',
        title: 'رسالة خاصة من @$currentUsername',
        body: content.isNotEmpty ? content : 'أرسل لك صورة مرفقة 📷',
        targetType: 'chat',
        targetId: conversationId,
      );
    }

    // Archive message event into segmented Telegram channel (7: private, 8: channel, 9: group)
    final targetConv = getConversationById(conversationId);
    final logChannelKey = (targetConv?.isChannel == true)
        ? TelegramStorageChannels.channelMessages
        : (targetConv?.isGroup == true)
            ? TelegramStorageChannels.groupMessages
            : TelegramStorageChannels.privateMessages;
    WadiqApiService.instance.logTelegramEvent(
      channelKey: logChannelKey,
      summary: 'رسالة جديدة',
      actor: currentUsername,
      payload: {
        'id': newMsg.id,
        'conversationId': conversationId,
        'sender': currentUsername,
        'recipient': cleanRecipient,
        'content': content.trim(),
        'mediaType': mediaType,
      },
    );

    // Log specialized attachments to their dedicated channels (image/video/file/gps/contact)
    if (mediaType == 'image') {
      WadiqApiService.instance.logTelegramEvent(
        channelKey: TelegramStorageChannels.chatImages,
        summary: 'صورة في المراسلات',
        actor: currentUsername,
        payload: {'conversationId': conversationId, 'url': mediaUrl},
      );
    } else if (mediaType == 'video') {
      WadiqApiService.instance.logTelegramEvent(
        channelKey: TelegramStorageChannels.chatVideos,
        summary: 'فيديو في المراسلات',
        actor: currentUsername,
        payload: {'conversationId': conversationId, 'url': mediaUrl},
      );
    } else if (mediaType == 'file') {
      WadiqApiService.instance.logTelegramEvent(
        channelKey: TelegramStorageChannels.files,
        summary: 'ملف في المراسلات',
        actor: currentUsername,
        payload: {'conversationId': conversationId, 'content': content.trim(), 'url': mediaUrl},
      );
    } else if (mediaType == 'location' || content.contains('maps.google') || content.contains('GPS')) {
      WadiqApiService.instance.logTelegramEvent(
        channelKey: TelegramStorageChannels.locationsGps,
        summary: 'موقع GPS مرسل',
        actor: currentUsername,
        payload: {'conversationId': conversationId, 'location': content.trim()},
      );
    } else if (mediaType == 'contact') {
      WadiqApiService.instance.logTelegramEvent(
        channelKey: TelegramStorageChannels.chatContactsAndStickers,
        summary: 'جهة اتصال مرسلة',
        actor: currentUsername,
        payload: {'conversationId': conversationId, 'contact': content.trim()},
      );
    }

    // Trigger external notification
    _triggerWebNotification(currentUsername, content);

    return true;
  }

  Future<bool> sendVoiceMessage({
    required String conversationId,
    required String duration,
    Uint8List? audioBytes,
    String fileName = 'voice_note.webm',
    String mimeType = 'audio/webm',
    String? recipientUsername,
  }) async {
    final currentUsername = _norm(AuthService.instance.currentUser.username);
    final cleanRecipient = recipientUsername != null ? _norm(recipientUsername) : null;
    final now = DateTime.now();
    final timeStr = '${now.hour}:${now.minute.toString().padLeft(2, '0')}';

    String? uploadedMediaUrl;
    if (audioBytes != null && audioBytes.isNotEmpty) {
      uploadedMediaUrl = await WadiqApiService.instance.uploadVoiceBytes(
        audioBytes,
        fileName: fileName,
        mimeType: mimeType,
        ownerUsername: currentUsername,
      );
      if (uploadedMediaUrl == null && audioBytes.length <= 2 * 1024 * 1024) {
        // Fallback inline audio data URI if backend upload was temporarily unavailable
        uploadedMediaUrl = 'data:$mimeType;base64,${base64Encode(audioBytes)}';
      }
    }

    if (uploadedMediaUrl == null || uploadedMediaUrl.isEmpty) {
      debugPrint('[ChatService] Aborting voice message: no recorded audio uploaded.');
      return false;
    }

    final newVoiceMsg = MessageModel(
      id: 'voice_${now.millisecondsSinceEpoch}',
      conversationId: conversationId,
      senderUsername: currentUsername,
      recipientUsername: cleanRecipient,
      content: 'تسجيل صوتي ($duration)',
      isVoice: true,
      voiceDuration: duration,
      mediaUrl: uploadedMediaUrl,
      mediaType: 'voice',
      isMe: true,
      time: timeStr,
      status: MessageStatus.sent,
      createdAt: now,
    );

    _messagesByConv.putIfAbsent(conversationId, () => []).add(newVoiceMsg);
    await _persistMessages(conversationId);

    var idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) {
      createOrOpenConversation(
        name: cleanRecipient != null && cleanRecipient.isNotEmpty ? cleanRecipient : conversationId,
        username: cleanRecipient ?? conversationId,
        isChannel: conversationId.startsWith('channel_'),
        isGroup: conversationId.startsWith('group_'),
      );
      idx = _conversations.indexWhere((c) => c.id == conversationId);
    }
    if (idx != -1) {
      _conversations[idx].lastMessage = '🎤 تسجيل صوتي ($duration)';
      _conversations[idx].time = timeStr;
      _persistConversations();
      await WadiqApiService.instance.saveUserChatToBackend(_conversations[idx].toMap());
    }
    final bool backendSaved = await WadiqApiService.instance.saveChatMessageToBackend(newVoiceMsg.toMap());
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.voiceNotes,
      summary: 'رسالة صوتية ($duration)',
      actor: currentUsername,
      payload: {
        'id': newVoiceMsg.id,
        'conversationId': conversationId,
        'recipient': cleanRecipient,
        'duration': duration,
        'mediaUrl': uploadedMediaUrl,
        'bytes': audioBytes?.length ?? 0,
      },
    );

    if (cleanRecipient != null && cleanRecipient.isNotEmpty) {
      NotificationService.instance.sendNotificationToUser(
        targetUsername: cleanRecipient,
        type: 'comment',
        title: '🎤 بصمة صوتية من @$currentUsername',
        body: 'رسالة صوتية ($duration)',
        targetType: 'chat',
        targetId: conversationId,
      );
    }

    bool supabaseSaved = false;
    final client = SupabaseConfig.client;
    if (client != null) {
      try {
        await client.from('messages').insert({
          'conversation_id': conversationId,
          'sender_username': currentUsername,
          'recipient_username': cleanRecipient,
          'content': 'تسجيل صوتي ($duration) [VOICE: $uploadedMediaUrl]',
          'created_at': now.toIso8601String(),
        });
        supabaseSaved = true;
      } catch (_) {}
    }

    final voiceList = _messagesByConv[conversationId];
    if (voiceList != null) {
      final vIdx = voiceList.indexWhere((m) => m.id == newVoiceMsg.id);
      if (vIdx != -1) {
        voiceList[vIdx] = voiceList[vIdx].copyWith(
          status: (backendSaved || supabaseSaved) ? MessageStatus.delivered : MessageStatus.failed,
        );
        await _persistMessages(conversationId);
      }
    }

    return backendSaved || supabaseSaved;
  }

  Future<bool> deleteMessage(String conversationId, String messageId) async {
    final ok = await WadiqApiService.instance.deleteChatMessageOnBackend(conversationId, messageId);
    if (!ok) return false;
    final list = _messagesByConv[conversationId];
    if (list != null) {
      list.removeWhere((m) => m.id == messageId);
      await _persistMessages(conversationId);
    }
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.deletedAndEditedMessages,
      summary: 'حذف رسالة',
      actor: AuthService.instance.currentUser.username,
      payload: {'conversationId': conversationId, 'messageId': messageId, 'action': 'delete'},
    );
    return true;
  }

  Future<bool> editMessage(String conversationId, String messageId, String newContent) async {
    final clean = newContent.trim();
    if (clean.isEmpty) return false;
    final list = _messagesByConv[conversationId];
    if (list != null) {
      final idx = list.indexWhere((m) => m.id == messageId);
      if (idx != -1 && !list[idx].isMe) {
        return false; // Strictly forbid editing other users' messages
      }
    }
    final ok = await WadiqApiService.instance.editChatMessageOnBackend(conversationId, messageId, clean);
    if (!ok) return false;
    if (list != null) {
      final idx = list.indexWhere((m) => m.id == messageId);
      if (idx != -1) {
        list[idx] = list[idx].copyWith(content: clean);
        await _persistMessages(conversationId);
      }
    }
    WadiqApiService.instance.logTelegramEvent(
      channelKey: TelegramStorageChannels.deletedAndEditedMessages,
      summary: 'تعديل رسالة',
      actor: AuthService.instance.currentUser.username,
      payload: {'conversationId': conversationId, 'messageId': messageId, 'action': 'edit', 'content': clean},
    );
    return true;
  }

  Future<void> markConversationRead(String conversationId) async {
    await WadiqApiService.instance.markChatReadOnBackend(conversationId);
  }

  Future<bool> leaveSpace(String conversationId) async {
    final ok = await WadiqApiService.instance.leaveChatOnBackend(conversationId);
    if (!ok) return false;
    _conversations.removeWhere((c) => c.id == conversationId);
    await _persistConversations();
    return true;
  }

  void updateMessageReactions(String conversationId, String messageId, String emoji, bool add) {
    final myUser = _norm(AuthService.instance.currentUser.username);
    final list = _messagesByConv[conversationId];
    if (list != null) {
      final idx = list.indexWhere((m) => m.id == messageId);
      if (idx != -1) {
        final currentReactions = List<String>.from(list[idx].reactions);
        // Enforce 1 reaction per user: remove any prior reaction from this user
        currentReactions.removeWhere((r) => r.contains('|') && r.split('|')[1] == myUser);
        if (add) {
          currentReactions.add('$emoji|$myUser');
        }
        list[idx] = list[idx].copyWith(reactions: currentReactions);
        _persistMessages(conversationId);
        WadiqApiService.instance.reactChatMessageOnBackend(
          conversationId: conversationId,
          messageId: messageId,
          emoji: emoji,
          add: add,
        );
        WadiqApiService.instance.logTelegramEvent(
          channelKey: TelegramStorageChannels.reactions,
          summary: add ? 'إضافة تفاعل $emoji' : 'إزالة تفاعل $emoji',
          actor: AuthService.instance.currentUser.username,
          payload: {
            'conversationId': conversationId,
            'messageId': messageId,
            'emoji': emoji,
            'action': add ? 'add' : 'remove',
          },
        );
      }
    }
  }

  void _triggerWebNotification(String sender, String text) {
    if (kIsWeb) {
      triggerWebBrowserNotification(sender, text);
    } else {
      NotificationService.instance.showLocalDeviceNotification('رسالة من @$sender', text);
    }
  }

  void subscribeToMessages(
    String conversationId,
    void Function(MessageModel) onNewMessage, {
    void Function(List<MessageModel>)? onSynced,
  }) {
    unsubscribe();
    final client = SupabaseConfig.client;

    if (client != null) {
      try {
        _activeChannel = client
            .channel('messages:$conversationId')
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'messages',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'conversation_id',
                value: conversationId,
              ),
              callback: (payload) {
                final newRecord = payload.newRecord;
                final currentUsername = _norm(AuthService.instance.currentUser.username);
                final msg = MessageModel.fromMap(newRecord, currentUsername);
                if (!msg.isMe) {
                  final list = _messagesByConv.putIfAbsent(conversationId, () => []);
                  if (!list.any((m) => m.id == msg.id)) {
                    list.add(msg);
                    _persistMessages(conversationId);
                    _triggerWebNotification(msg.senderUsername, msg.content);
                    onNewMessage(msg);
                  }
                }
              },
            )
            .subscribe();
      } catch (_) {}
    }

    // Live Backend two-way sync loop (ensures DM / Group / Channel & Voice delivery every 2s)
    _syncTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      try {
        final previous = _messagesByConv[conversationId] ?? [];
        final previousIds = previous.map((m) => m.id).toSet();
        final latest = await fetchMessages(conversationId);
        final newIncoming = latest.where((m) => !previousIds.contains(m.id)).toList();
        for (final msg in newIncoming) {
          if (!msg.isMe) {
            _triggerWebNotification(msg.senderUsername, msg.isVoice ? '🎤 رسالة صوتية' : msg.content);
            onNewMessage(msg);
          }
        }
        if (onSynced != null && latest.length != previous.length) {
          onSynced(latest);
        }
      } catch (_) {}
    });
  }

  void unsubscribe() {
    _syncTimer?.cancel();
    _syncTimer = null;
    _activeChannel?.unsubscribe();
    _activeChannel = null;
  }
}
