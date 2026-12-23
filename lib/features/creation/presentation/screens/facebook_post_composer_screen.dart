import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/widgets/wadiq_avatar.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import '../widgets/audience_selection_sheet.dart';
import '../widgets/comments_privacy_sheet.dart';
import '../widgets/friends_picker_sheet.dart';
import '../widgets/instagram_image_cropper_screen.dart';
import 'post_publish_settings_screen.dart';

class FacebookPostComposerScreen extends StatefulWidget {
  final bool? initialDarkMode;
  final bool? initialZoomed;

  const FacebookPostComposerScreen({
    super.key,
    this.initialDarkMode,
    this.initialZoomed,
  });

  @override
  State<FacebookPostComposerScreen> createState() => _FacebookPostComposerScreenState();
}

class _FacebookPostComposerScreenState extends State<FacebookPostComposerScreen> {
  final TextEditingController _contentController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  late bool _isDarkMode;
  late bool _isZoomed;

  // Attached media
  final List<Uint8List> _imagesBytes = [];

  // Metadata
  String? _selectedLocation;
  Set<String> _taggedFriends = {};

  // Settings
  AudienceType _audience = AudienceType.public;
  Set<String> _customAudienceUsers = {};
  Set<String> _exceptAudienceUsers = {};

  bool _allowComments = true;
  AudienceType _whoCanComment = AudienceType.public;
  Set<String> _customCommenters = {};
  Set<String> _exceptCommenters = {};

  @override
  void initState() {
    super.initState();
    final uri = Uri.base;
    final queryTheme = uri.queryParameters['theme'];
    if (queryTheme == 'dark') {
      _isDarkMode = true;
    } else if (queryTheme == 'light') {
      _isDarkMode = false;
    } else {
      _isDarkMode = widget.initialDarkMode ?? AuthSessionTheme.isDarkMode;
    }

    final queryZoom = uri.queryParameters['zoom'];
    if (queryZoom == 'min' || queryZoom == 'false') {
      _isZoomed = false;
    } else {
      _isZoomed = widget.initialZoomed ?? true;
    }

    _contentController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickImageFromGallery() async {
    try {
      if (!kIsWeb) {
        await Permission.photos.request();
      }
      final imgs = await _picker.pickMultiImage(
        imageQuality: 85,
        maxWidth: 1440,
        maxHeight: 1440,
      );
      if (imgs.isNotEmpty) {
        final List<Uint8List> loaded = [];
        for (final img in imgs) {
          loaded.add(await img.readAsBytes());
        }
        if (!mounted) return;
        setState(() {
          _imagesBytes.addAll(loaded);
          _isZoomed = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر اختيار الصورة: $e')),
        );
      }
    }
  }

  Future<void> _takePhotoWithCamera() async {
    try {
      final img = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
        maxWidth: 1440,
        maxHeight: 1440,
      );
      if (img != null) {
        final bytes = await img.readAsBytes();
        if (!mounted) return;
        setState(() {
          _imagesBytes.add(bytes);
          _isZoomed = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر التقاط الصورة: $e')),
        );
      }
    }
  }

  Future<void> _openCropperForImage(int index) async {
    if (index < 0 || index >= _imagesBytes.length) return;
    final res = await Navigator.push<InstagramCropResult>(
      context,
      MaterialPageRoute(
        builder: (_) => InstagramImageCropperScreen(imageBytes: _imagesBytes[index]),
      ),
    );
    if (res != null && mounted) {
      setState(() {
        _imagesBytes[index] = res.bytes;
      });
    }
  }

  void _pickFriendsToTag() {
    FriendsPickerSheet.show(
      context,
      title: "الإشارة إلى الأصدقاء",
      subtitle: "حدد من تريد الإشارة إليهم في المنشور",
      initialSelected: _taggedFriends,
      onConfirmed: (selected) {
        setState(() {
          _taggedFriends = selected;
        });
      },
    );
  }

  void _pickLocation() {
    final searchController = TextEditingController();
    final defaultLocations = [
      "بغداد، العراق 🇮🇶",
      "جامعة بغداد - الجادرية",
      "الجامعة التكنولوجية",
      "جامعة النهرين",
      "أربيل، إقليم كردستان",
      "البصرة، العراق",
      "النجف الأشرف",
      "كربلاء المقدسة",
      "الموصل، العراق",
      "المكتبة المركزية العامة",
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _isDarkMode ? const Color(0xFF0D1813) : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final query = searchController.text.trim().toLowerCase();
            final filtered = defaultLocations.where((l) => l.toLowerCase().contains(query)).toList();

            return Padding(
              padding: EdgeInsets.only(
                left: 18,
                right: 18,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "تحديد الموقع الجغرافي",
                        style: TextStyle(
                          color: _isDarkMode ? Colors.white : const Color(0xFF1A261E),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: Icon(Icons.close, color: _isDarkMode ? Colors.white60 : Colors.black54),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: _isDarkMode ? const Color(0xFF13221C) : const Color(0xFFF0F5F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _isDarkMode ? const Color(0xFF1E3127) : const Color(0xFFE2EDE5)),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: TextField(
                      controller: searchController,
                      style: TextStyle(color: _isDarkMode ? Colors.white : const Color(0xFF1A261E), fontSize: 14),
                      decoration: InputDecoration(
                        hintText: "ابحث عن موقع أو اكتب اسم جامعتك/مدينتك...",
                        hintStyle: TextStyle(color: _isDarkMode ? Colors.white38 : Colors.black38, fontSize: 13),
                        border: InputBorder.none,
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF6E9979),
                          size: 20,
                        ),
                        prefixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 0),
                      ),
                      onChanged: (_) => setSheetState(() {}),
                      onSubmitted: (val) {
                        if (val.trim().isNotEmpty) {
                          setState(() => _selectedLocation = val.trim());
                          Navigator.pop(ctx);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    tileColor: _isDarkMode ? const Color(0xFF1B2E24) : const Color(0xFFE8F3EC),
                    leading: Icon(Icons.my_location_rounded, color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF6E9979)),
                    title: Text(
                      "تحديد موقعي المباشر تلقائياً 📍",
                      style: TextStyle(
                        color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF2E633C),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      "استخدام موقعك الحالي المكتشف",
                      style: TextStyle(color: _isDarkMode ? Colors.white60 : Colors.black54, fontSize: 12),
                    ),
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
                        if (!serviceEnabled) {
                          messenger.showSnackBar(
                            const SnackBar(content: Text("يرجى تفعيل خدمة الموقع (GPS) على الجهاز")),
                          );
                          return;
                        }
                        LocationPermission perm = await Geolocator.checkPermission();
                        if (perm == LocationPermission.denied) {
                          perm = await Geolocator.requestPermission();
                        }
                        if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
                          messenger.showSnackBar(
                            const SnackBar(content: Text("تم رفض صلاحية الموقع. يرجى السماح بها من الإعدادات.")),
                          );
                          return;
                        }
                        final pos = await Geolocator.getCurrentPosition(
                          locationSettings: const LocationSettings(
                            accuracy: LocationAccuracy.medium,
                            timeLimit: Duration(seconds: 8),
                          ),
                        );
                        final lat = pos.latitude.toStringAsFixed(4);
                        final lng = pos.longitude.toStringAsFixed(4);
                        if (!mounted) return;
                        setState(() => _selectedLocation = "موقعي الحالي ($lat, $lng) 📍");
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        messenger.showSnackBar(
                          SnackBar(content: Text("تعذر تحديد الموقع الحالي: $e")),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 160,
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final loc = filtered[idx];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.location_on, color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF6E9979), size: 20),
                          title: Text(loc, style: TextStyle(color: _isDarkMode ? Colors.white : const Color(0xFF1A261E), fontSize: 14)),
                          onTap: () {
                            setState(() => _selectedLocation = loc);
                            Navigator.pop(ctx);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openAudienceSheet() {
    AudienceSelectionSheet.show(
      context,
      initialType: _audience,
      initialCustomUsers: _customAudienceUsers,
      initialExceptUsers: _exceptAudienceUsers,
      onSelected: (type, custom, except) {
        setState(() {
          _audience = type;
          _customAudienceUsers = custom;
          _exceptAudienceUsers = except;
        });
      },
    );
  }

  void _openSettingsMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: _isDarkMode ? const Color(0xFF0D1813) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.public, color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF6E9979)),
              title: Text("جمهور المنشور", style: TextStyle(color: _isDarkMode ? Colors.white : const Color(0xFF1A261E))),
              subtitle: Text(_getAudienceLabel(), style: TextStyle(color: _isDarkMode ? Colors.white54 : Colors.black54, fontSize: 12)),
              onTap: () {
                Navigator.pop(ctx);
                _openAudienceSheet();
              },
            ),
            ListTile(
              leading: Icon(Icons.chat_bubble_outline, color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF6E9979)),
              title: Text("خصوصية التعليقات", style: TextStyle(color: _isDarkMode ? Colors.white : const Color(0xFF1A261E))),
              subtitle: Text(
                _allowComments ? "مفعلة" : "معطلة",
                style: TextStyle(color: _isDarkMode ? Colors.white54 : Colors.black54, fontSize: 12),
              ),
              onTap: () {
                Navigator.pop(ctx);
                CommentsPrivacySheet.show(
                  context,
                  initialAllowComments: _allowComments,
                  initialWhoCanComment: _whoCanComment,
                  initialCustomCommenters: _customCommenters,
                  initialExceptCommenters: _exceptCommenters,
                  onSaved: (allow, who, custom, except) {
                    setState(() {
                      _allowComments = allow;
                      _whoCanComment = who;
                      _customCommenters = custom;
                      _exceptCommenters = except;
                    });
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String _getAudienceLabel() {
    switch (_audience) {
      case AudienceType.public:
        return "العامة 🌍";
      case AudienceType.friends:
        return "الأصدقاء 👥";
      case AudienceType.custom:
        return "محددون (${_customAudienceUsers.length}) 👤";
      case AudienceType.except:
        return "باستثناء (${_exceptAudienceUsers.length}) 🚫";
    }
  }

  void _onNext() {
    final text = _contentController.text.trim();
    if (text.isEmpty && _imagesBytes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("يرجى كتابة نص المنشور أو إرفاق صورة أولاً")),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PostPublishSettingsScreen(
          content: text,
          imagesBytes: _imagesBytes,
          location: _selectedLocation,
          taggedFriends: _taggedFriends.toList(),
          initialAudience: _audience,
          initialCustomAudience: _customAudienceUsers,
          initialExceptAudience: _exceptAudienceUsers,
          initialAllowComments: _allowComments,
          initialWhoCanComment: _whoCanComment,
          initialCustomCommenters: _customCommenters,
          initialExceptCommenters: _exceptCommenters,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Exact theme colors matching Screen 8 mockups
    final bgColor = _isDarkMode ? const Color(0xFF081016) : Colors.white;
    final titleColor = _isDarkMode ? Colors.white : const Color(0xFF1C2A20);
    final accentColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF6E9979);
    final cardBorder = _isDarkMode ? const Color(0xFF2F4B3C) : const Color(0xFF9BB2A3);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: Column(
            children: [
              // 1. Top Header Bar: [✕] on right, [إنشاء منشور] in center, [التالي] on left
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Right: Close ✕
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: Icon(
                        Icons.close_rounded,
                        color: _isDarkMode ? accentColor : const Color(0xFF768A7D),
                        size: 20,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),

                    // Center: إنشاء منشور (tapping toggles zoom state)
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _isZoomed = !_isZoomed;
                        });
                      },
                      child: Text(
                        "إنشاء منشور",
                        style: TextStyle(
                          color: titleColor,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    // Left: التالي
                    OutlinedButton(
                      onPressed: _onNext,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: _isDarkMode ? const Color(0xFF283E32) : const Color(0xFFC5D4C9),
                          width: 1.2,
                        ),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        minimumSize: Size.zero,
                        backgroundColor: Colors.transparent,
                      ),
                      child: Text(
                        "التالي",
                        style: TextStyle(
                          color: titleColor,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Middle Body: Minimized vs Maximized
              Expanded(
                child: _isZoomed
                    ? _buildMaximizedBody(titleColor, accentColor, cardBorder)
                    : _buildMinimizedBody(titleColor, accentColor, cardBorder),
              ),

              // 3. Floating Wavy Scalloped Bottom Toolbar
              Padding(
                padding: const EdgeInsets.only(bottom: 16, top: 8),
                child: Center(
                  child: SizedBox(
                    width: 290,
                    height: 52,
                    child: CustomPaint(
                      painter: WavyScallopPainter(
                        borderColor: cardBorder,
                        fillColor: _isDarkMode ? const Color(0xFF091410) : const Color(0xFFF3F8F5),
                      ),
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            // 1. Gallery
                            _buildWavyIcon(
                              icon: Icons.photo_library_outlined,
                              color: accentColor,
                              onTap: _pickImageFromGallery,
                            ),
                            // 2. Camera
                            _buildWavyIcon(
                              icon: Icons.camera_alt_outlined,
                              color: accentColor,
                              onTap: _takePhotoWithCamera,
                            ),
                            // 3. Add Friend
                            _buildWavyIcon(
                              icon: Icons.person_add_alt_outlined,
                              color: accentColor,
                              onTap: _pickFriendsToTag,
                            ),
                            // 4. Location Pin
                            _buildWavyIcon(
                              icon: Icons.location_on_outlined,
                              color: accentColor,
                              onTap: _pickLocation,
                            ),
                            // 5. Settings
                            _buildWavyIcon(
                              icon: Icons.settings_outlined,
                              color: accentColor,
                              onTap: _openSettingsMenu,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- MINIMIZED BODY (عند التصغير) ---
  Widget _buildMinimizedBody(Color titleColor, Color accentColor, Color cardBorder) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Column(
        children: [
          const SizedBox(height: 10),
          // Large Concentric Circular Avatar with Arabic 'ط'
          Center(
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: cardBorder, width: 1.5),
              ),
              padding: const EdgeInsets.all(4),
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: cardBorder, width: 1.5),
                ),
                padding: const EdgeInsets.all(2),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: _isDarkMode
                          ? [const Color(0xFF385744), const Color(0xFF557B62)]
                          : [const Color(0xFF70987A), const Color(0xFF8EB598)],
                    ),
                  ),
                  child: WadiqAvatar(
                    fallbackInitial: AuthService.instance.currentUser.fullName.isNotEmpty
                        ? AuthService.instance.currentUser.fullName[0]
                        : 'و',
                    avatarUrl: AuthService.instance.currentUser.avatarUrl,
                    radius: 50,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            AuthService.instance.currentUser.fullName,
            style: TextStyle(
              color: titleColor,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 22),

          // Ruled Notebook Paper Card
          GestureDetector(
            onTap: () {
              setState(() {
                _isZoomed = true;
              });
            },
            child: Container(
              width: double.infinity,
              height: 360,
              decoration: BoxDecoration(
                color: _isDarkMode ? const Color(0xFF0A141A) : Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: cardBorder, width: 1.5),
              ),
              child: CustomPaint(
                painter: RuledPaperPainter(
                  lineColor: _isDarkMode ? const Color(0xFF14242C) : const Color(0xFFE8F1EB),
                  lineSpacing: 18.0,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Text(
                      "بم تفكر؟",
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  // --- MAXIMIZED BODY (عند التكبير) ---
  Widget _buildMaximizedBody(Color titleColor, Color accentColor, Color cardBorder) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top-right User info row (Avatar + طالب جامعي + العامة pill)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: cardBorder, width: 1.5),
                ),
                padding: const EdgeInsets.all(2),
                child: WadiqAvatar(
                  fallbackInitial: AuthService.instance.currentUser.fullName.isNotEmpty
                      ? AuthService.instance.currentUser.fullName[0]
                      : 'و',
                  avatarUrl: AuthService.instance.currentUser.avatarUrl,
                  radius: 21,
                ),
              ),
              const SizedBox(width: 12),

              // Name + Audience pill
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AuthService.instance.currentUser.fullName,
                    style: TextStyle(
                      color: titleColor,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: _openAudienceSheet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _isDarkMode ? const Color(0xFF273E31) : const Color(0xFF789E83),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _audience == AudienceType.public ? "العامة" : _getAudienceLabel(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.public, color: Colors.white, size: 13),
                          const SizedBox(width: 2),
                          const Icon(Icons.arrow_drop_down, color: Colors.white, size: 16),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 28),

          // Big Title / Hint: بم تفكر؟
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: TextField(
              controller: _contentController,
              maxLines: null,
              minLines: 8,
              style: TextStyle(
                color: titleColor,
                fontSize: 20,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText: "بم تفكر؟",
                hintStyle: TextStyle(
                  color: _isDarkMode ? Colors.white : const Color(0xFF1C2A20),
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),

          // Attached Images Preview if any (full image via BoxFit.contain + Crop button)
          if (_imagesBytes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: SizedBox(
                height: 210,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _imagesBytes.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    return Stack(
                      children: [
                        Container(
                          width: 210,
                          height: 210,
                          decoration: BoxDecoration(
                            color: _isDarkMode ? const Color(0xFF0D2321) : const Color(0xFFF3F8F5),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: cardBorder, width: 1),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(13),
                            child: Image.memory(
                              _imagesBytes[index],
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 8,
                          left: 8,
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _imagesBytes.removeAt(index);
                              });
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.7),
                                shape: BoxShape.circle,
                              ),
                              padding: const EdgeInsets.all(5),
                              child: const Icon(Icons.close, color: Colors.white, size: 16),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 8,
                          right: 8,
                          child: GestureDetector(
                            onTap: () => _openCropperForImage(index),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFF109F6B),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.crop_rounded, color: Colors.white, size: 15),
                                  SizedBox(width: 4),
                                  Text(
                                    'قص وتعديل',
                                    style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildWavyIcon({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(4),
        child: Icon(icon, color: color, size: 22),
      ),
    );
  }
}

// --- WAVY SCALLOP PAINTER (كبسولة الحواف المموجة طبق الأصل 100%) ---
class WavyScallopPainter extends CustomPainter {
  final Color borderColor;
  final Color fillColor;

  WavyScallopPainter({
    required this.borderColor,
    required this.fillColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paintFill = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;

    final paintStroke = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    final w = size.width;
    final h = size.height;
    final r = h / 2;
    const n = 5;
    final segW = (w - 2 * r) / n;
    const waveAmp = 3.5;

    // Start at top-left end of the top curve
    path.moveTo(r, waveAmp);

    // Draw top wavy scallops
    for (int i = 0; i < n; i++) {
      final startX = r + i * segW;
      final midX = startX + segW / 2;
      final endX = startX + segW;

      path.cubicTo(
        startX + segW * 0.25,
        -waveAmp,
        startX + segW * 0.25,
        -waveAmp,
        midX,
        -waveAmp,
      );
      path.cubicTo(
        startX + segW * 0.75,
        -waveAmp,
        startX + segW * 0.75,
        waveAmp,
        endX,
        waveAmp,
      );
    }

    // Right rounded end cap
    path.arcToPoint(
      Offset(w - r, h - waveAmp),
      radius: Radius.circular(r),
      clockwise: true,
    );

    // Draw bottom wavy scallops (from right to left)
    for (int i = n - 1; i >= 0; i--) {
      final startX = r + (i + 1) * segW;
      final midX = r + (i + 0.5) * segW;
      final endX = r + i * segW;

      path.cubicTo(
        startX - segW * 0.25,
        h + waveAmp,
        startX - segW * 0.25,
        h + waveAmp,
        midX,
        h + waveAmp,
      );
      path.cubicTo(
        startX - segW * 0.75,
        h + waveAmp,
        startX - segW * 0.75,
        h - waveAmp,
        endX,
        h - waveAmp,
      );
    }

    // Left rounded end cap
    path.arcToPoint(
      Offset(r, waveAmp),
      radius: Radius.circular(r),
      clockwise: true,
    );

    canvas.drawPath(path, paintFill);
    canvas.drawPath(path, paintStroke);
  }

  @override
  bool shouldRepaint(covariant WavyScallopPainter oldDelegate) {
    return oldDelegate.borderColor != borderColor || oldDelegate.fillColor != fillColor;
  }
}

// --- RULED PAPER PAINTER (ورقة الدفتر المسطرة طبق الأصل) ---
class RuledPaperPainter extends CustomPainter {
  final Color lineColor;
  final double lineSpacing;

  RuledPaperPainter({
    required this.lineColor,
    this.lineSpacing = 18.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0;

    double y = 48.0; // Start below "بم تفكر؟"
    while (y < size.height - 14) {
      canvas.drawLine(Offset(16, y), Offset(size.width - 16, y), paint);
      y += lineSpacing;
    }
  }

  @override
  bool shouldRepaint(covariant RuledPaperPainter oldDelegate) {
    return oldDelegate.lineColor != lineColor || oldDelegate.lineSpacing != lineSpacing;
  }
}
