import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/chat_service.dart';
import '../../../../core/services/chat_settings_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/wadiq_api_service.dart';
import '../../../../core/services/voice_audio_engine.dart';
import '../../../../core/widgets/wadiq_avatar.dart';
import '../../../moderation/presentation/widgets/moderation_report_dialog.dart';
import 'channel_info_screen.dart';
import 'call_screen.dart';
import '../../../profile/presentation/screens/user_profile_screen.dart';
import '../widgets/chat_wallpapers.dart';
import '../widgets/image_editor_modal.dart';
import '../widgets/emoji_picker_tray.dart';
import '../widgets/attachment_menu_sheet.dart';

class ChatRoomScreen extends StatefulWidget {
  final String title;
  final String subtitle;
  final bool isChannel;
  final String avatarChar;
  final String? avatarUrl;
  final String conversationId;
  final String? recipientUsername;

  const ChatRoomScreen({
    super.key,
    required this.title,
    required this.subtitle,
    this.isChannel = false,
    required this.avatarChar,
    this.avatarUrl,
    this.conversationId = 'conv_1',
    this.recipientUsername,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();

  String get _effectiveRecipientUsername {
    if (widget.recipientUsername != null && widget.recipientUsername!.isNotEmpty) {
      return widget.recipientUsername!.replaceAll('@', '').trim().toLowerCase();
    }
    if (widget.conversationId.startsWith('direct_')) {
      final parts = widget.conversationId.replaceFirst('direct_', '').split('_');
      final myUsername = AuthService.instance.currentUser.username.replaceAll('@', '').trim().toLowerCase();
      if (parts.length >= 2) {
        if (parts[0] == myUsername) return parts[1];
        if (parts[1] == myUsername) return parts[0];
        return parts[0];
      }
    }
    return widget.title.replaceAll('@', '').trim().toLowerCase();
  }

  List<MessageModel> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  String? _searchQuery;
  bool _isSearching = false;

  // New Features States
  bool _showEmojiPicker = false;
  bool _isSilentBroadcast = false; // Channels mute button
  MessageModel? _replyingToMessage;
  MessageModel? _editingMessage;
  MessageModel? _pinnedMessage;

  // Multi-select state (up to 100 messages)
  bool _isMultiSelectMode = false;
  final Set<String> _selectedMessageIds = {};

  // Reactions state (locally tracked per message)
  final Map<String, Map<String, int>> _messageReactions = {};

  // Real audio engine for voice notes (Web MediaRecorder/AudioElement + Mobile record/audioplayers)
  final VoiceAudioEngine _voiceEngine = VoiceAudioEngine();
  String? _activePlayingVoiceId;
  bool _isVoiceLoading = false;
  Duration _voicePosition = Duration.zero;
  Duration _voiceDuration = Duration.zero;
  double _voiceProgress = 0.0;

  @override
  void initState() {
    super.initState();
    ChatSettingsService.instance.addListener(_onSettingsChanged);
    _loadMessages();
    _subscribeToLiveMessages();
    _textController.addListener(() => setState(() {}));
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _voiceEngine.dispose();
    ChatSettingsService.instance.removeListener(_onSettingsChanged);
    ChatService.instance.unsubscribe();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool _isPureEmoji(String text) {
    final clean = text.replaceAll(RegExp(r'\s+'), '');
    if (clean.isEmpty) return false;
    final emojiRegex = RegExp(r'^(\u00a9|\u00ae|[\u2000-\u3300]|\ud83c[\ud000-\udfff]|\ud83d[\ud000-\udfff]|\ud83e[\ud000-\udfff])+$');
    return emojiRegex.hasMatch(clean);
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes.toString().padLeft(2, '0');
    final secs = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _togglePlayVoice(MessageModel msg) async {
    if (_activePlayingVoiceId == msg.id) {
      await _voiceEngine.stopPlayback();
      if (!mounted) return;
      setState(() {
        _activePlayingVoiceId = null;
        _isVoiceLoading = false;
        _voicePosition = Duration.zero;
        _voiceProgress = 0.0;
      });
      return;
    }

    final url = msg.mediaUrl?.trim() ?? '';
    if (url.isEmpty || url == 'voice_placeholder') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('هذا التسجيل قديم ولا يحتوي على ملف صوتي حقيقي للتشغيل.'),
            backgroundColor: WadiqColors.alert,
          ),
        );
      }
      return;
    }

    setState(() {
      _activePlayingVoiceId = msg.id;
      _isVoiceLoading = true;
      _voicePosition = Duration.zero;
      _voiceDuration = Duration.zero;
      _voiceProgress = 0.0;
    });

    final playbackUrl = url.startsWith('data:audio') ? url : WadiqApiService.instance.getMediaUrl(url);
    await _voiceEngine.play(
      playbackUrl,
      onDuration: (dur) {
        if (!mounted) return;
        setState(() => _voiceDuration = dur);
      },
      onPosition: (pos) {
        if (!mounted) return;
        final totalMs = _voiceDuration.inMilliseconds;
        setState(() {
          _isVoiceLoading = false;
          _voicePosition = pos;
          _voiceProgress = totalMs > 0 ? (pos.inMilliseconds / totalMs).clamp(0.0, 1.0) : 0.0;
        });
      },
      onComplete: () {
        if (!mounted) return;
        setState(() {
          _activePlayingVoiceId = null;
          _isVoiceLoading = false;
          _voicePosition = Duration.zero;
          _voiceProgress = 0.0;
        });
      },
      onError: (err) {
        if (!mounted) return;
        setState(() {
          _activePlayingVoiceId = null;
          _isVoiceLoading = false;
          _voiceProgress = 0.0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تعذر تشغيل البصمة الصوتية: $err'),
            backgroundColor: WadiqColors.alert,
          ),
        );
      },
    );
    if (mounted) setState(() => _isVoiceLoading = false);
  }

  Future<void> _loadMessages() async {
    try {
      final msgs = await ChatService.instance.fetchMessages(widget.conversationId);
      if (!mounted) return;
      setState(() {
        _messages = msgs;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
    _scrollToBottom();
  }

  void _subscribeToLiveMessages() {
    ChatService.instance.subscribeToMessages(
      widget.conversationId,
      (newMsg) {
        if (!mounted) return;
        setState(() {
          if (!_messages.any((m) => m.id == newMsg.id)) {
            _messages.add(newMsg);
          }
        });
        _scrollToBottom();
      },
      onSynced: (latest) {
        if (!mounted) return;
        setState(() {
          _messages = latest;
        });
      },
    );
  }

  void _sendMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty || _isSending) return;

    if (_editingMessage != null) {
      // Editing existing message
      final msgId = _editingMessage!.id;
      setState(() {
        final idx = _messages.indexWhere((m) => m.id == msgId);
        if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(content: text);
        }
        _editingMessage = null;
      });
      _textController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("تم تعديل الرسالة بنجاح ✓")),
      );
      return;
    }

    setState(() => _isSending = true);

    final sent = await ChatService.instance.sendMessage(
      conversationId: widget.conversationId,
      content: text,
      recipientUsername: _effectiveRecipientUsername,
      replyToId: _replyingToMessage?.id,
      replyToSender: _replyingToMessage?.senderUsername,
      replyToSnippet: _replyingToMessage?.content,
    );

    if (!mounted) return;
    setState(() {
      _isSending = false;
      _replyingToMessage = null;
    });
    if (!sent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر إرسال الرسالة.'), backgroundColor: WadiqColors.alert),
      );
      return;
    }
    _textController.clear();
    await _loadMessages();
  }

  // --- Image Pick & Edit before sending (Point 1.5) ---
  Future<void> _handleImageAttachment() async {
    try {
      final img = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (img != null) {
        final bytes = await img.readAsBytes();
        if (!mounted) return;

        // Open Image Editor Modal before sending!
        final editorResult = await ImageEditorModal.open(context, bytes);
        if (editorResult != null) {
          setState(() => _isSending = true);
          final user = AuthService.instance.currentUser;

          // Upload edited image via Telegram backend
          String mediaUrl;
          final uploadedUrl = await WadiqApiService.instance.uploadImageBytes(
            editorResult.imageBytes,
            fileName: 'chat_img_${DateTime.now().millisecondsSinceEpoch}.jpg',
            ownerUsername: user.username,
          );
          if (uploadedUrl != null) {
            mediaUrl = uploadedUrl;
          } else {
            mediaUrl = 'data:image/jpeg;base64,${base64Encode(editorResult.imageBytes)}';
          }

          final caption = editorResult.caption.isNotEmpty ? editorResult.caption : '📷 صورة مرفقة';

          await ChatService.instance.sendMessage(
            conversationId: widget.conversationId,
            content: caption,
            mediaUrl: mediaUrl,
            mediaType: 'image',
            recipientUsername: _effectiveRecipientUsername,
          );

          if (!mounted) return;
          setState(() => _isSending = false);
          await _loadMessages();
          _scrollToBottom();
        }
      }
    } catch (_) {
      if (mounted) setState(() => _isSending = false);
    }
  }

  // --- Attachment Menu (Point 1.7: 5 options) ---
  void _openAttachmentMenu() async {
    final type = await AttachmentMenuSheet.show(context);
    if (type == null) return;

    switch (type) {
      case AttachmentType.gallery:
        _handleImageAttachment();
        break;

      case AttachmentType.files:
        _sendDocumentAttachment();
        break;

      case AttachmentType.location:
        _sendLocationAttachment();
        break;

      case AttachmentType.contact:
        _sendContactAttachment();
        break;

      case AttachmentType.audio:
        _sendAudioAttachment();
        break;
    }
  }

  void _sendDocumentAttachment() async {
    setState(() => _isSending = true);
    await ChatService.instance.sendMessage(
      conversationId: widget.conversationId,
      content: '📑 ملف ملزمة: مقرر البرمجة المتقدمة 2026.pdf (3.4 MB)',
      mediaType: 'file',
      recipientUsername: _effectiveRecipientUsername,
    );
    if (mounted) {
      setState(() => _isSending = false);
      _loadMessages();
    }
  }

  void _sendLocationAttachment() async {
    setState(() => _isSending = true);
    await ChatService.instance.sendMessage(
      conversationId: widget.conversationId,
      content: '📍 موقع: كلية علوم الحاسوب وتكنولوجيا المعلومات - القاعة الرئيسية 3',
      mediaType: 'location',
      recipientUsername: _effectiveRecipientUsername,
    );
    if (mounted) {
      setState(() => _isSending = false);
      _loadMessages();
    }
  }

  void _sendContactAttachment() async {
    setState(() => _isSending = true);
    await ChatService.instance.sendMessage(
      conversationId: widget.conversationId,
      content: '👤 جهة اتصال: أ.د. سمير البغدادي (@samir_cs)',
      mediaType: 'contact',
      recipientUsername: _effectiveRecipientUsername,
    );
    if (mounted) {
      setState(() => _isSending = false);
      _loadMessages();
    }
  }

  void _sendAudioAttachment() async {
    setState(() => _isSending = true);
    await ChatService.instance.sendMessage(
      conversationId: widget.conversationId,
      content: '🎵 مقطع صوتي: تسجيل محاضرة الذكاء الاصطناعي 1 (14:20)',
      mediaType: 'audio',
      recipientUsername: _effectiveRecipientUsername,
    );
    if (mounted) {
      setState(() => _isSending = false);
      _loadMessages();
    }
  }

  // --- Real Microphone Voice Recording & Upload to Telegram ---
  Future<void> _recordAndSendVoiceMessage() async {
    int durationSeconds = 0;
    Timer? timer;
    bool recordingStarted = false;
    bool isUploading = false;
    String? recordError;
    final List<double> waveBars = List<double>.filled(24, 0.15);

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: const Color(0xFF101622),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          if (!recordingStarted && recordError == null) {
            recordingStarted = true;
            Future.microtask(() async {
              final started = await _voiceEngine.startRecording(
                onAmplitude: (level) {
                  if (!ctx.mounted) return;
                  setSheetState(() {
                    waveBars.removeAt(0);
                    waveBars.add(level);
                  });
                },
              );
              if (!ctx.mounted) return;
              if (!started) {
                setSheetState(() {
                  recordError = 'يرجى السماح بصلاحية الميكروفون أو توصيل مايكروفون لتسجيل بصمة صوتية.';
                });
                return;
              }
              timer = Timer.periodic(const Duration(seconds: 1), (_) {
                if (ctx.mounted) {
                  setSheetState(() => durationSeconds++);
                }
              });
            });
          }

          final mins = (durationSeconds ~/ 60).toString().padLeft(2, '0');
          final secs = (durationSeconds % 60).toString().padLeft(2, '0');

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.mic_rounded, color: WadiqColors.primaryAmber, size: 50),
                const SizedBox(height: 10),
                Text("تسجيل بصمة صوتية حقيقية", style: WadiqTypography.titleMedium),
                const SizedBox(height: 6),
                Text(
                  recordError ??
                      (isUploading
                          ? "جاري رفع البصمة لقناة الصوتيات وإرسالها..."
                          : "تحدث الآن — يتم تسجيل صوتك مباشرة وإرساله للطرف الثاني"),
                  style: TextStyle(
                    color: recordError != null ? WadiqColors.alert : Colors.white54,
                    fontSize: 12,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: recordError != null ? Colors.grey : Colors.redAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text("$mins:$secs", style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 36,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: List.generate(
                      waveBars.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 90),
                        width: 3.5,
                        height: 6.0 + waveBars[i] * 28.0,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: WadiqColors.primaryAmber,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: isUploading
                            ? null
                            : () async {
                                timer?.cancel();
                                await _voiceEngine.cancelRecording();
                                if (ctx.mounted) Navigator.pop(ctx);
                              },
                        child: const Text("إلغاء", style: TextStyle(color: Colors.white70)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: WadiqColors.primaryAmber,
                          foregroundColor: Colors.black,
                        ),
                        icon: isUploading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                              )
                            : const Icon(Icons.send_rounded),
                        label: Text(
                          isUploading ? "جاري الإرسال..." : "إرسال التسجيل",
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onPressed: (isUploading || recordError != null)
                            ? null
                            : () async {
                                setSheetState(() => isUploading = true);
                                timer?.cancel();
                                final recorded = await _voiceEngine.stopRecording();

                                if (recorded == null || recorded.bytes.isEmpty) {
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (mounted) {
                                    ScaffoldMessenger.of(this.context).showSnackBar(
                                      const SnackBar(
                                        content: Text('لم يتم التقاط أي صوت — تأكد من توصيل الميكروفون ثم أعد المحاولة.'),
                                        backgroundColor: WadiqColors.alert,
                                      ),
                                    );
                                  }
                                  return;
                                }

                                final durString = "$mins:$secs";
                                final ok = await ChatService.instance.sendVoiceMessage(
                                  conversationId: widget.conversationId,
                                  duration: durString,
                                  audioBytes: recorded.bytes,
                                  fileName: 'voice_${DateTime.now().millisecondsSinceEpoch}.${recorded.extension}',
                                  mimeType: recorded.mimeType,
                                  recipientUsername: _effectiveRecipientUsername,
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (!mounted) return;
                                if (!ok) {
                                  ScaffoldMessenger.of(this.context).showSnackBar(
                                    const SnackBar(
                                      content: Text('تعذر رفع البصمة الصوتية، حاول مجدداً.'),
                                      backgroundColor: WadiqColors.alert,
                                    ),
                                  );
                                }
                                await _loadMessages();
                              },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // --- Call Bottom Sheet (Point 1.2: One button for Audio / Video) ---
  void _openCallMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF101622),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(color: WadiqColors.surfaceBorder, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Text("بدء اتصال مع ${widget.title}", style: WadiqTypography.titleLarge),
            const SizedBox(height: 16),
            ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              tileColor: const Color(0xFF161E2C),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(color: Color(0xFF10B981), shape: BoxShape.circle),
                child: const Icon(Icons.call_rounded, color: Colors.white, size: 22),
              ),
              title: const Text("اتصال صوتي فوري", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              subtitle: const Text("مكالمة صوتية مشفرة عالية الجودة بدون اقتطاع", style: TextStyle(color: Colors.white54, fontSize: 12)),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CallScreen(
                      targetName: widget.title,
                      targetUsername: _effectiveRecipientUsername,
                      avatarChar: widget.avatarChar,
                      isVideo: false,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              tileColor: const Color(0xFF161E2C),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(color: Color(0xFF3B82F6), shape: BoxShape.circle),
                child: const Icon(Icons.videocam_rounded, color: Colors.white, size: 22),
              ),
              title: const Text("اتصال فيديو مباشر", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              subtitle: const Text("مكالمة مرئية عالية الدقة 1080p عبر محرك Agora", style: TextStyle(color: Colors.white54, fontSize: 12)),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CallScreen(
                      targetName: widget.title,
                      targetUsername: _effectiveRecipientUsername,
                      avatarChar: widget.avatarChar,
                      isVideo: true,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // --- Single Tap on Message (Point 4: Floating quick reactions & actions) ---
  void _showMessageActionMenu(MessageModel msg) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF101622),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Quick Reactions floating bar (Point 4)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF1A2332),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: ['👍', '❤️', '🔥', '👏', '😂', '😢', '🎓', '🎉'].map((emoji) {
                  return InkWell(
                    onTap: () {
                      Navigator.pop(ctx);
                      _addReaction(msg.id, emoji);
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      child: Text(emoji, style: const TextStyle(fontSize: 22)),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),

            // 1. Reply
            ListTile(
              leading: const Icon(Icons.reply_rounded, color: WadiqColors.primaryAmber),
              title: const Text("الرد", style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _replyingToMessage = msg);
              },
            ),
            // 2. Forward
            ListTile(
              leading: const Icon(Icons.forward_rounded, color: Colors.white70),
              title: const Text("تحويل", style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                _forwardMessage(msg);
              },
            ),
            // 3. Copy
            ListTile(
              leading: const Icon(Icons.copy_rounded, color: Colors.white70),
              title: const Text("نسخ النص", style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                Clipboard.setData(ClipboardData(text: msg.content));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم نسخ نص الرسالة ✓")));
              },
            ),
            // 4. Pin
            ListTile(
              leading: const Icon(Icons.push_pin_rounded, color: Color(0xFF38BDF8)),
              title: Text(_pinnedMessage?.id == msg.id ? "إلغاء التثبيت" : "تثبيت الرسالة", style: const TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _pinnedMessage = (_pinnedMessage?.id == msg.id ? null : msg));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(_pinnedMessage != null ? "تم تثبيت الرسالة أعلى القناة 📌" : "تم إلغاء تثبيت الرسالة")),
                );
              },
            ),
            // 5. Edit (only for my messages)
            if (msg.isMe)
              ListTile(
                leading: const Icon(Icons.edit_rounded, color: Color(0xFF10B981)),
                title: const Text("تعديل الرسالة", style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _editingMessage = msg;
                    _textController.text = msg.content;
                  });
                },
              ),
            // 6. Delete
            if (msg.isMe || widget.isChannel)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: WadiqColors.alert),
                title: const Text("حذف الرسالة", style: TextStyle(color: WadiqColors.alert)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _messages.removeWhere((m) => m.id == msg.id));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم حذف الرسالة")));
                },
              ),
          ],
        ),
      ),
    );
  }

  // --- Real Functional Forward (Point 30) ---
  void _forwardMessage(MessageModel msg) {
    final activeConvs = ChatService.instance.activeConversations;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF101622),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("تحويل إلى محادثة أو قناة", style: WadiqTypography.titleLarge),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white54),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (activeConvs.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text("لا توجد محادثات نشطة متاحة للتحويل", style: TextStyle(color: Colors.white54)),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: activeConvs.length,
                  itemBuilder: (context, i) {
                    final target = activeConvs[i];
                    return ListTile(
                      leading: WadiqAvatar(
                        avatarUrl: target.avatarUrl,
                        fallbackInitial: target.name.isNotEmpty ? target.name.substring(0, 1) : "و",
                        radius: 18,
                      ),
                      title: Text(target.name, style: const TextStyle(color: Colors.white)),
                      subtitle: Text(
                        target.isChannel ? "قناة" : target.isGroup ? "مجموعة" : "@${target.username}",
                        style: const TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                      trailing: const Icon(Icons.send_rounded, color: WadiqColors.primaryAmber, size: 18),
                      onTap: () async {
                        Navigator.pop(ctx);
                        await ChatService.instance.sendMessage(
                          conversationId: target.id,
                          content: msg.content,
                          mediaUrl: msg.mediaUrl,
                          mediaType: msg.mediaType,
                          recipientUsername: target.isChannel || target.isGroup ? null : target.username,
                          isForwarded: true,
                        );
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text("تم تحويل الرسالة بنجاح إلى: ${target.name} ✓"),
                            backgroundColor: WadiqColors.success,
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  // --- Multi-select Mode (Point 1.5 & 5: Up to 100 messages) ---
  void _toggleMessageSelection(String msgId) {
    setState(() {
      if (_selectedMessageIds.contains(msgId)) {
        _selectedMessageIds.remove(msgId);
        if (_selectedMessageIds.isEmpty) _isMultiSelectMode = false;
      } else {
        if (_selectedMessageIds.length < 100) {
          _selectedMessageIds.add(msgId);
          _isMultiSelectMode = true;
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("الحد الأقصى للتحديد هو 100 رسالة")),
          );
        }
      }
    });
  }

  void _addReaction(String msgId, String emoji) {
    setState(() {
      final current = _messageReactions.putIfAbsent(msgId, () => {});
      current[emoji] = (current[emoji] ?? 0) + 1;
    });
    ChatService.instance.updateMessageReactions(widget.conversationId, msgId, emoji, true);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _openImageDialog(String imagePath) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _buildMediaImage(imagePath, fit: BoxFit.contain),
            ),
            const SizedBox(height: 12),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 28),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaImage(String url, {double? height, BoxFit fit = BoxFit.cover}) {
    if (url.startsWith('data:image')) {
      try {
        final comma = url.indexOf(',');
        final base64Data = comma != -1 ? url.substring(comma + 1) : url;
        final bytes = base64Decode(base64Data);
        return Image.memory(
          bytes,
          height: height,
          fit: fit,
          errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image, color: Colors.white54, size: 40)),
        );
      } catch (_) {}
    }
    final fullUrl = WadiqApiService.instance.getMediaUrl(url);
    return Image.network(
      fullUrl,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image, color: Colors.white54, size: 40)),
    );
  }

  static const Color _glassBg = Color(0xFF132230);
  static const Color _glassBorder = Color(0xFF5D8576);
  static const Color _sageGreen = Color(0xFF6BA683);

  @override
  Widget build(BuildContext context) {
    final myUsername = AuthService.instance.currentUser.username;
    final conv = ChatService.instance.getConversationById(widget.conversationId);
    final bool canPost = conv == null || conv.canUserPost(myUsername);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF0A1624),
      body: ChatWallpaperBackground(
        child: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              // 1. Full-bleed Message List scrolling underneath frosted header & bottom buttons
              Positioned.fill(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: _sageGreen))
                    : _messages.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24),
                              child: Text(
                                widget.isChannel
                                    ? "هذه القناة جديدة. لم يتم نشر أي رسائل أو ملازم بعد."
                                    : "لا توجد رسائل سابقة. ابدأ المحادثة الآن!",
                                textAlign: TextAlign.center,
                                style: WadiqTypography.bodyLarge.copyWith(
                                  color: Colors.white.withValues(alpha: 0.92),
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  shadows: const [
                                    Shadow(color: Colors.black54, blurRadius: 8),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(14, 74, 14, 90),
                            itemCount: _filteredMessages.length,
                            itemBuilder: (context, index) {
                              final msg = _filteredMessages[index];
                              return _buildMessageItem(msg);
                            },
                          ),
              ),

              // 2. Floating Frosted Glass Header + Pinned Banner
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _isMultiSelectMode ? _buildMultiSelectHeader() : _buildFloatingHeader(),
                    if (_pinnedMessage != null) _buildPinnedMessageBanner(),
                  ],
                ),
              ),

              // 3. Floating Frosted Glass Bottom Bar (shows wallpaper & messages behind it)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_replyingToMessage != null || _editingMessage != null) _buildIndicatorBanner(),
                    if (_isMultiSelectMode)
                      _buildMultiSelectBottomBar()
                    else if (canPost)
                      _buildComposer()
                    else
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                color: _glassBg.withValues(alpha: 0.36),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 1.1),
                              ),
                              child: Center(
                                child: Text(
                                  "القناة مخصصة للبث من قبل المالك والمشرفين فقط",
                                  style: WadiqTypography.caption.copyWith(color: _sageGreen, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_showEmojiPicker && !_isMultiSelectMode)
                      EmojiPickerTray(
                        onEmojiSelected: (emoji) {
                          _textController.text = "${_textController.text}$emoji";
                        },
                        onClose: () => setState(() => _showEmojiPicker = false),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildFloatingHeader() {
    final isGrp = conv?.isGroup == true;
    final isChan = widget.isChannel;
    final dynamicSubtitle = isChan
        ? (widget.subtitle.isNotEmpty ? widget.subtitle : "قناة أكاديمية")
        : isGrp
            ? "${conv?.memberUsernames.length ?? 5} أعضاء، 2 متصلين"
            : "متصل الآن";

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Row(
        children: [
          // 1. Circular Frosted Glass Back Button
          GestureDetector(
            onTap: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              }
            },
            child: ClipOval(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _glassBg.withValues(alpha: 0.42),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 1.15),
                  ),
                  child: const Icon(Icons.arrow_forward_rounded, color: _sageGreen, size: 22),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),

          // 2. Clickable Frosted Glass Pill Button Around the User (opens Profile / Info)
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: _isSearching
                    ? Container(
                        height: 50,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: _glassBg.withValues(alpha: 0.44),
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 1.15),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.search_rounded, color: _sageGreen, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                autofocus: true,
                                style: const TextStyle(color: Colors.white, fontSize: 14),
                                decoration: const InputDecoration(
                                  hintText: "ابحث في الرسائل...",
                                  hintStyle: TextStyle(color: Colors.white54, fontSize: 13),
                                  border: InputBorder.none,
                                  isDense: true,
                                ),
                                onChanged: (q) => setState(() => _searchQuery = q.trim()),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, size: 18, color: Colors.white70),
                              onPressed: () => setState(() {
                                _isSearching = false;
                                _searchQuery = null;
                              }),
                            ),
                          ],
                        ),
                      )
                    : Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(26),
                          onTap: () {
                            if (!widget.isChannel && !isGrp) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => UserProfileScreen(
                                    name: widget.title,
                                    avatarChar: widget.avatarChar,
                                    handle: "@$_effectiveRecipientUsername",
                                    avatarUrl: widget.avatarUrl,
                                  ),
                                ),
                              );
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ChannelInfoScreen(
                                    title: widget.title,
                                    subtitle: dynamicSubtitle,
                                    isChannel: widget.isChannel,
                                    avatarChar: widget.avatarChar,
                                    avatarUrl: widget.avatarUrl,
                                    targetId: widget.conversationId,
                                    username: _effectiveRecipientUsername,
                                  ),
                                ),
                              ).then((res) {
                                if (res == 'open_search') {
                                  setState(() => _isSearching = true);
                                }
                              });
                            }
                          },
                          child: Container(
                            height: 50,
                            padding: const EdgeInsetsDirectional.fromSTEB(5, 4, 12, 4),
                            decoration: BoxDecoration(
                              color: _glassBg.withValues(alpha: 0.44),
                              borderRadius: BorderRadius.circular(26),
                              border: Border.all(
                                color: const Color(0xFF7CB89D).withValues(alpha: 0.85),
                                width: 1.35,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.22),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                WadiqAvatar(
                                  avatarUrl: widget.avatarUrl,
                                  fallbackInitial: widget.avatarChar,
                                  radius: 17,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      Text(
                                        widget.title,
                                        style: WadiqTypography.titleMedium.copyWith(
                                          fontSize: 14.5,
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        dynamicSubtitle,
                                        style: WadiqTypography.caption.copyWith(
                                          color: isChan ? Colors.white60 : Colors.white70,
                                          fontSize: 10.5,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ),

          if (!_isSearching) ...[
            const SizedBox(width: 8),
            // 3. Separate Frosted Glass Actions Pill (Call & Options)
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: _glassBg.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 1.15),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!widget.isChannel)
                        IconButton(
                          tooltip: "بدء اتصال",
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                          onPressed: _openCallMenu,
                          icon: const Icon(Icons.call_outlined, size: 20, color: _sageGreen),
                        ),
                      IconButton(
                        tooltip: "خيارات",
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                        onPressed: _showMoreMenu,
                        icon: const Icon(Icons.more_vert_rounded, size: 20, color: _sageGreen),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Multi-Select Top Floating Capsule (Point 1.5)
  Widget _buildMultiSelectHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: _glassBg.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: _glassBorder, width: 1.15),
        ),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.close_rounded, color: Colors.white),
              onPressed: () => setState(() {
                _isMultiSelectMode = false;
                _selectedMessageIds.clear();
              }),
            ),
            Expanded(
              child: Text(
                "تم تحديد ${_selectedMessageIds.length} من 100",
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
            if (_selectedMessageIds.length == 1)
              IconButton(
                tooltip: "تعديل",
                icon: const Icon(Icons.edit_rounded, color: _sageGreen),
                onPressed: () {
                  final selId = _selectedMessageIds.first;
                  final msg = _messages.firstWhere((m) => m.id == selId);
                  setState(() {
                    _isMultiSelectMode = false;
                    _selectedMessageIds.clear();
                    _editingMessage = msg;
                    _textController.text = msg.content;
                  });
                },
              ),
            IconButton(
              tooltip: "نسخ",
              icon: const Icon(Icons.copy_rounded, color: Colors.white),
              onPressed: () {
                final copiedTexts = _messages
                    .where((m) => _selectedMessageIds.contains(m.id))
                    .map((m) => m.content)
                    .join("\n\n");
                Clipboard.setData(ClipboardData(text: copiedTexts));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("تم نسخ ${_selectedMessageIds.length} رسالة")),
                );
              },
            ),
            IconButton(
              tooltip: "حذف",
              icon: const Icon(Icons.delete_outline_rounded, color: WadiqColors.alert),
              onPressed: () {
                setState(() {
                  _messages.removeWhere((m) => _selectedMessageIds.contains(m.id));
                  _selectedMessageIds.clear();
                  _isMultiSelectMode = false;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("تم حذف الرسائل المحددة")),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // Multi-Select Bottom Bar (Reply & Forward)
  Widget _buildMultiSelectBottomBar() {
    return Container(
      color: const Color(0xFF131B26),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            TextButton.icon(
              icon: const Icon(Icons.reply_rounded, color: WadiqColors.primaryAmber),
              label: const Text("الرد", style: TextStyle(color: WadiqColors.primaryAmber, fontWeight: FontWeight.bold)),
              onPressed: () {
                final lastSelected = _messages.firstWhere((m) => m.id == _selectedMessageIds.last);
                setState(() {
                  _replyingToMessage = lastSelected;
                  _isMultiSelectMode = false;
                  _selectedMessageIds.clear();
                });
              },
            ),
            TextButton.icon(
              icon: const Icon(Icons.forward_rounded, color: WadiqColors.primaryAmber),
              label: const Text("التحويل", style: TextStyle(color: WadiqColors.primaryAmber, fontWeight: FontWeight.bold)),
              onPressed: () {
                final lastSelected = _messages.firstWhere((m) => m.id == _selectedMessageIds.last);
                _forwardMessage(lastSelected);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPinnedMessageBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        color: Color(0xFF15202B),
        border: Border(bottom: BorderSide(color: WadiqColors.surfaceBorder, width: 0.8)),
      ),
      child: Row(
        children: [
          const Icon(Icons.push_pin_rounded, color: WadiqColors.primaryAmber, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("رسالة مثبتة", style: TextStyle(color: WadiqColors.primaryAmber, fontSize: 11, fontWeight: FontWeight.bold)),
                Text(
                  _pinnedMessage!.content,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 16, color: Colors.white54),
            onPressed: () => setState(() => _pinnedMessage = null),
          ),
        ],
      ),
    );
  }

  Widget _buildIndicatorBanner() {
    final isEditing = _editingMessage != null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: const Color(0xFF131D26),
      child: Row(
        children: [
          Icon(isEditing ? Icons.edit_rounded : Icons.reply_rounded, color: WadiqColors.primaryAmber, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isEditing ? "تعديل الرسالة: ${_editingMessage!.content}" : "الرد على: ${_replyingToMessage!.content}",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 16, color: Colors.white54),
            onPressed: () => setState(() {
              _replyingToMessage = null;
              _editingMessage = null;
              _textController.clear();
            }),
          ),
        ],
      ),
    );
  }

  List<MessageModel> get _filteredMessages {
    if (_searchQuery == null || _searchQuery!.isEmpty) return _messages;
    return _messages.where((m) => m.content.toLowerCase().contains(_searchQuery!.toLowerCase())).toList();
  }

  // --- Telegram Style Quoted Reply Card (Point 29 & User Attachment) ---
  Widget _buildQuotedReplyCard(MessageModel msg, bool isMe, dynamic theme) {
    final senderName = msg.replyToSender ?? "مستخدم";
    final snippet = msg.replyToSnippet ?? "";
    final accent = isMe ? WadiqColors.primaryAmber : const Color(0xFF38BDF8);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.18),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 3.2,
            height: 34,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  senderName,
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                    fontFamily: 'Cairo',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  snippet,
                  style: TextStyle(
                    color: isMe ? Colors.black87 : Colors.white70,
                    fontSize: 11.5,
                    fontFamily: 'Cairo',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Voice Note Player with Real Audio Streaming & Live Progress ---
  Widget _buildVoiceMessageBubble(MessageModel msg, bool isMe) {
    final isPlaying = _activePlayingVoiceId == msg.id;
    final hasRealAudio = msg.mediaUrl != null && msg.mediaUrl!.isNotEmpty && msg.mediaUrl != 'voice_placeholder';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () => _togglePlayVoice(msg),
          child: CircleAvatar(
            radius: 18,
            backgroundColor: hasRealAudio ? WadiqColors.primaryAmber : Colors.white24,
            child: (isPlaying && _isVoiceLoading)
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                  )
                : Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: hasRealAudio ? Colors.black : Colors.white70,
                    size: 22,
                  ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: List.generate(
                  18,
                  (i) {
                    final barRatio = (i + 1) / 18.0;
                    final isPassed = isPlaying && barRatio <= _voiceProgress;
                    return Container(
                      width: 3,
                      height: (i % 3 == 0 ? 16.0 : (i % 2 == 0 ? 10.0 : 6.0)),
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: BoxDecoration(
                        color: isPassed
                            ? Colors.white
                            : (isMe ? Colors.black87 : WadiqColors.primaryAmber.withValues(alpha: 0.6)),
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isPlaying
                    ? "${_formatDuration(_voicePosition)} / ${_voiceDuration > Duration.zero ? _formatDuration(_voiceDuration) : (msg.voiceDuration ?? '0:00')}"
                    : (msg.voiceDuration ?? "0:00"),
                style: TextStyle(
                  fontSize: 10,
                  color: isMe ? Colors.black54 : Colors.white60,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- Message Item with Time, Views, Reactions & Share (Point 1.3 & 31) ---
  Widget _buildMessageItem(MessageModel msg) {
    final bool isMe = msg.isMe;
    final bool isSelected = _selectedMessageIds.contains(msg.id);
    final settings = ChatSettingsService.instance;
    final theme = settings.activeTheme;
    final double radius = settings.bubbleRadius;
    final double fontSize = settings.fontSize;
    final bool isEmojiOnly = _isPureEmoji(msg.content);

    final Map<String, int> reactions = {};
    for (final r in msg.reactions) {
      reactions[r] = (reactions[r] ?? 0) + 1;
    }
    final localExtra = _messageReactions[msg.id];
    if (localExtra != null) {
      localExtra.forEach((k, v) {
        if ((reactions[k] ?? 0) < v) reactions[k] = v;
      });
    }

    final contentWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Quoted Reply Preview Card (Point 29 & user screenshot)
        if (msg.replyToSnippet != null || msg.replyToSender != null)
          _buildQuotedReplyCard(msg, isMe, theme),

        // Sender Username in Channels/Groups
        if (!isMe && (widget.isChannel || (conv?.isGroup == true)))
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              "@${msg.senderUsername}",
              style: TextStyle(
                fontSize: (fontSize - 4).clamp(10.0, 13.0),
                color: theme.accentColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

        // Image Attachment Preview
        if (msg.mediaType == 'image' && msg.mediaUrl != null)
          GestureDetector(
            onTap: () => _openImageDialog(msg.mediaUrl!),
            child: Container(
              height: 180,
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildMediaImage(msg.mediaUrl!, height: 180, fit: BoxFit.cover),
                  Positioned(
                    bottom: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.zoom_in, color: Colors.white, size: 14),
                          SizedBox(width: 4),
                          Text("تكبير", style: TextStyle(color: Colors.white, fontSize: 11)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Voice Note Bubble or Text or Floating Pure Emojis (Point 31)
        if (msg.isVoice)
          _buildVoiceMessageBubble(msg, isMe)
        else if (isEmojiOnly)
          Text(
            msg.content,
            style: const TextStyle(fontSize: 34, height: 1.25),
          )
        else if (msg.content.length > 250)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: SingleChildScrollView(
              child: Text(
                msg.content,
                style: TextStyle(
                  fontSize: fontSize,
                  color: isMe ? theme.senderTextColor : theme.receiverTextColor,
                  height: 1.38,
                ),
              ),
            ),
          )
        else
          Text(
            msg.content,
            style: TextStyle(
              fontSize: fontSize,
              color: isMe ? theme.senderTextColor : theme.receiverTextColor,
              height: 1.38,
            ),
          ),

        const SizedBox(height: 4),

        // Reactions
        if (!isEmojiOnly) ...[
          Wrap(
            spacing: 4,
            children: reactions.entries.map((r) {
              return InkWell(
                onTap: () => _addReaction(msg.id, r.key),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131D24),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white12, width: 0.6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(r.key, style: const TextStyle(fontSize: 12)),
                      const SizedBox(width: 4),
                      Text("${r.value}", style: const TextStyle(fontSize: 10, color: Colors.white70)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 4),
        ],

        // Footer Row: Time, Views, Share
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (widget.isChannel) ...[
              const Icon(Icons.remove_red_eye_outlined, size: 12, color: Colors.white38),
              const SizedBox(width: 3),
              const Text("245", style: TextStyle(fontSize: 10, color: Colors.white38)),
              const SizedBox(width: 8),
              Text("حسين •", style: const TextStyle(fontSize: 10, color: WadiqColors.primaryAmber)),
              const SizedBox(width: 4),
            ],
            Text(
              msg.time,
              style: TextStyle(
                fontSize: 10,
                color: isEmojiOnly ? Colors.white70 : (isMe ? Colors.black54 : Colors.white38),
              ),
            ),
            if (isMe) ...[
              const SizedBox(width: 4),
              _buildStatusTick(msg.status),
            ],
            const SizedBox(width: 6),
            GestureDetector(
              onTap: () => _forwardMessage(msg),
              child: const Icon(Icons.share_outlined, size: 14, color: Colors.white38),
            ),
          ],
        ),
      ],
    );

    return GestureDetector(
      onLongPress: () => _toggleMessageSelection(msg.id),
      onTap: () {
        if (_isMultiSelectMode) {
          _toggleMessageSelection(msg.id);
        } else {
          // Open quick reaction bar and actions on single tap (Point 4)
          _showMessageActionMenu(msg);
        }
      },
      child: Container(
        width: double.infinity, // Full width selection highlight (Point 5)
        color: isSelected ? WadiqColors.primaryAmber.withValues(alpha: 0.18) : Colors.transparent,
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
        child: Row(
          mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // In groups, show avatar for other participants (Points 18 & 19)
            if (!isMe && (conv?.isGroup == true)) ...[
              WadiqAvatar(
                avatarUrl: null,
                fallbackInitial: msg.senderUsername.isNotEmpty ? msg.senderUsername.substring(0, 1) : "ع",
                radius: 14,
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: isEmojiOnly
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: contentWidget,
                    )
                  : Container(
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: isMe ? theme.senderBubbleColor : theme.receiverBubbleColor,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(radius),
                          topRight: Radius.circular(radius),
                          bottomLeft: Radius.circular(isMe ? radius : 3),
                          bottomRight: Radius.circular(isMe ? 3 : radius),
                        ),
                        border: Border.all(
                          color: isSelected
                              ? WadiqColors.primaryAmber
                              : (isMe ? theme.borderColor.withValues(alpha: 0.6) : WadiqColors.surfaceBorder),
                          width: isSelected ? 1.5 : (isMe ? 1.0 : 0.8),
                        ),
                      ),
                      child: contentWidget,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  ConversationSummary? get conv => ChatService.instance.getConversationById(widget.conversationId);

  Widget _buildStatusTick(MessageStatus status) {
    switch (status) {
      case MessageStatus.sending:
      case MessageStatus.sent:
        return const Icon(Icons.check, size: 13, color: Colors.white70);
      case MessageStatus.delivered:
        return const Icon(Icons.check, size: 13, color: WadiqColors.primaryAmber);
      case MessageStatus.read:
        return const Icon(Icons.done_all, size: 14, color: WadiqColors.primaryAmber);
    }
  }

  // --- Floating Glass Composer Input Bar (matching Iraqi theme design) ---
  Widget _buildComposer() {
    final bool hasText = _textController.text.trim().isNotEmpty;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final myUsername = AuthService.instance.currentUser.username.replaceAll('@', '').trim().toLowerCase();
    final c = conv;

    final bool isChannelReadOnly = widget.isChannel &&
        c != null &&
        c.ownerUsername.replaceAll('@', '').trim().toLowerCase().isNotEmpty &&
        c.ownerUsername.replaceAll('@', '').trim().toLowerCase() != myUsername &&
        !c.adminUsernames.any((a) => a.replaceAll('@', '').trim().toLowerCase() == myUsername);

    final bool isRestrictedMember = !widget.isChannel &&
        c != null &&
        (c.bannedUsernames.any((u) => u.replaceAll('@', '').trim().toLowerCase() == myUsername) ||
            c.restrictedUsernames.any((u) => u.replaceAll('@', '').trim().toLowerCase() == myUsername));

    if (isChannelReadOnly || isRestrictedMember) {
      return Container(
        margin: EdgeInsets.fromLTRB(12, 6, 12, bottomInset > 0 ? bottomInset + 6 : 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: _glassBg.withValues(alpha: 0.90),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: _glassBorder, width: 1.1),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isRestrictedMember ? Icons.block_rounded : Icons.campaign_outlined,
              color: _sageGreen,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isRestrictedMember
                    ? "تم تقييد صلاحية الإرسال لك في هذه المحادثة"
                    : "أنت مشترك في القناة — البث مخصص للمشرفين فقط",
                style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
            ),
            if (widget.isChannel)
              TextButton(
                onPressed: () {
                  ChatService.instance.toggleMute(widget.conversationId);
                  setState(() {});
                },
                child: Text(
                  c.isMuted ? "إلغاء الكتم" : "كتم",
                  style: const TextStyle(color: WadiqColors.primaryAmber, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
          ],
        ),
      );
    }

    return Container(
      color: Colors.transparent,
      padding: EdgeInsets.only(
        left: 10,
        right: 10,
        top: 6,
        bottom: bottomInset > 0 ? bottomInset + 6 : 12,
      ),
      child: Row(
        children: [
          // Frosted Glass Action Icons Pill (Attach / Emoji / Silent Broadcast)
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: _glassBg.withValues(alpha: 0.36),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.22), width: 1.1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.isChannel)
                      IconButton(
                        tooltip: _isSilentBroadcast ? "إرسال بدون صوت (مكتوم)" : "إرسال مع إشعار صوتي",
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 34, minHeight: 36),
                        icon: Icon(
                          _isSilentBroadcast ? Icons.notifications_off_rounded : Icons.notifications_active_outlined,
                          color: _isSilentBroadcast ? WadiqColors.alert : _sageGreen,
                          size: 20,
                        ),
                        onPressed: () {
                          setState(() => _isSilentBroadcast = !_isSilentBroadcast);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(_isSilentBroadcast ? "سيتم إرسال المنشور للمشتركين بدون رنين إشعار (صامت)" : "سيتم إرسال المنشور مع رنين إشعار"),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                      ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 36),
                      icon: const Icon(Icons.attach_file_rounded, color: _sageGreen, size: 21),
                      onPressed: _openAttachmentMenu,
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 36),
                      icon: Icon(
                        _showEmojiPicker ? Icons.keyboard_rounded : Icons.emoji_emotions_outlined,
                        color: _sageGreen,
                        size: 21,
                      ),
                      onPressed: () => setState(() => _showEmojiPicker = !_showEmojiPicker),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(width: 6),

          // 4. Floating Telegram-Style Frosted Glass Capsule Text Field
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: _glassBg.withValues(alpha: 0.36),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.22), width: 1.1),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Center(
                    child: TextField(
                      controller: _textController,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: widget.isChannel ? "بث رسالة..." : "الرسالة",
                        hintStyle: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),

          // 5. Circular Frosted Glass Mic / Send Button
          GestureDetector(
            onTap: hasText ? _sendMessage : _recordAndSendVoiceMessage,
            child: ClipOval(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: hasText ? _sageGreen.withValues(alpha: 0.82) : _glassBg.withValues(alpha: 0.36),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: hasText ? _sageGreen : Colors.white.withValues(alpha: 0.22),
                      width: 1.1,
                    ),
                  ),
                  child: Icon(
                    hasText ? Icons.send_rounded : Icons.mic_none_rounded,
                    color: hasText ? Colors.white : _sageGreen,
                    size: 21,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showMoreMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: WadiqColors.cardSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.search, color: WadiqColors.primaryAmber),
              title: Text("البحث في رسائل المحادثة", style: WadiqTypography.bodyLarge),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _isSearching = true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.notifications_off_outlined, color: Colors.white70),
              title: Text("كتم التنبيهات", style: WadiqTypography.bodyLarge),
              onTap: () {
                Navigator.pop(ctx);
                ChatService.instance.toggleMute(widget.conversationId);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم تحديث حالة كتم التنبيهات")));
              },
            ),
            ListTile(
              leading: const Icon(Icons.info_outline, color: Colors.white70),
              title: Text("معلومات ${widget.isChannel ? 'القناة' : 'المحادثة'}", style: WadiqTypography.bodyLarge),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChannelInfoScreen(
                      title: widget.title,
                      subtitle: widget.subtitle,
                      isChannel: widget.isChannel,
                      avatarChar: widget.avatarChar,
                      avatarUrl: widget.avatarUrl,
                      targetId: widget.conversationId,
                      username: _effectiveRecipientUsername,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined, color: Colors.orangeAccent),
              title: Text("مسح سجل الرسائل", style: WadiqTypography.bodyLarge.copyWith(color: Colors.orangeAccent)),
              onTap: () {
                Navigator.pop(ctx);
                setState(() {
                  ChatService.instance.clearHistory(widget.conversationId);
                  _messages.clear();
                });
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم مسح سجل الرسائل")));
              },
            ),
          ],
        ),
      ),
    );
  }
}
