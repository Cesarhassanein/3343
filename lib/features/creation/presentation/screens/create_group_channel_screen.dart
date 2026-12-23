import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/services/chat_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/wadiq_api_service.dart';
import '../../../auth/presentation/screens/register_screen.dart';

// Pixel-perfect custom megaphone painter matching the user's mockup without sound rays
class MegaphonePainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  MegaphonePainter({required this.color, this.strokeWidth = 2.4});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    // Bell opening on right (vertical ellipse)
    final bellRect = Rect.fromCenter(
      center: Offset(w * 0.84, h * 0.44),
      width: w * 0.20,
      height: h * 0.64,
    );
    canvas.drawOval(bellRect, paint);

    // Mouthpiece on left (small rounded rect)
    final mouthRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.06, h * 0.38, w * 0.12, h * 0.12),
      Radius.circular(w * 0.03),
    );
    canvas.drawRRect(mouthRect, paint);

    // Top cone line
    final conePath = Path();
    conePath.moveTo(w * 0.18, h * 0.38);
    conePath.lineTo(w * 0.84, h * 0.12);

    // Bottom cone line
    conePath.moveTo(w * 0.18, h * 0.50);
    conePath.lineTo(w * 0.84, h * 0.76);
    canvas.drawPath(conePath, paint);

    // Handle underneath
    final handlePath = Path();
    handlePath.moveTo(w * 0.30, h * 0.48);
    handlePath.lineTo(w * 0.30, h * 0.80);
    handlePath.arcToPoint(
      Offset(w * 0.42, h * 0.80),
      radius: Radius.circular(w * 0.06),
      clockwise: false,
    );
    handlePath.lineTo(w * 0.44, h * 0.53);
    canvas.drawPath(handlePath, paint);
  }

  @override
  bool shouldRepaint(covariant MegaphonePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

class CreateGroupOrChannelScreen extends StatefulWidget {
  final bool isChannel;
  final bool? initialDarkMode;
  final int? initialStep;

  const CreateGroupOrChannelScreen({
    super.key,
    required this.isChannel,
    this.initialDarkMode,
    this.initialStep,
  });

  @override
  State<CreateGroupOrChannelScreen> createState() => _CreateGroupOrChannelScreenState();
}

class _CreateGroupOrChannelScreenState extends State<CreateGroupOrChannelScreen> {
  late bool _isDarkMode;
  int _currentStep = 0; // 0: صورة واسم, 1: المعرف والنبذة, 2: تأكيد

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  String? _avatarBase64;
  Uint8List? _avatarBytes;
  bool _isLoading = false;
  bool _isCheckingHandle = false;
  bool? _isHandleAvailable;
  Timer? _handleDebounce;

  @override
  void initState() {
    super.initState();
    final uri = Uri.base;
    if (uri.queryParameters.containsKey('theme')) {
      _isDarkMode = uri.queryParameters['theme'] != 'light';
    } else {
      _isDarkMode = widget.initialDarkMode ?? AuthSessionTheme.isDarkMode;
    }

    if (uri.queryParameters.containsKey('step')) {
      final s = int.tryParse(uri.queryParameters['step']!) ?? 1;
      _currentStep = (s - 1).clamp(0, 2);
    } else if (widget.initialStep != null) {
      _currentStep = widget.initialStep!.clamp(0, 2);
    }

    // Only set default preview if empty in step 3
    if (_currentStep == 2) {
      if (_nameController.text.isEmpty) {
        _nameController.text = widget.isChannel ? "قناة الرياضيات العامة" : "قروب الرياضيات العامة";
      }
      if (_usernameController.text.isEmpty) {
        _usernameController.text = "math_univ";
      }
    }
  }

  @override
  void dispose() {
    _handleDebounce?.cancel();
    _nameController.dispose();
    _usernameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _onHandleChanged(String val) {
    _handleDebounce?.cancel();
    final clean = val.replaceAll('@', '').trim().toLowerCase();
    if (clean.length < 3) {
      setState(() {
        _isHandleAvailable = null;
        _isCheckingHandle = false;
      });
      return;
    }
    setState(() => _isCheckingHandle = true);
    _handleDebounce = Timer(const Duration(milliseconds: 450), () async {
      final localExists = ChatService.instance.getConversationById('channel_$clean') != null ||
          ChatService.instance.getConversationById('group_$clean') != null;
      if (localExists) {
        if (mounted) setState(() { _isHandleAvailable = false; _isCheckingHandle = false; });
        return;
      }
      bool remoteExists = false;
      try {
        final remote = await ChatService.instance.searchRemoteChannelsAndGroups(clean);
        remoteExists = remote.any((c) => c.username.toLowerCase() == clean);
        if (!remoteExists) {
          remoteExists = await WadiqApiService.instance.checkUserExists(clean);
        }
      } catch (_) {}
      if (mounted) {
        setState(() {
          _isHandleAvailable = !remoteExists;
          _isCheckingHandle = false;
        });
      }
    });
  }

  void _toggleTheme() {
    setState(() {
      _isDarkMode = !_isDarkMode;
      AuthSessionTheme.isDarkMode = _isDarkMode;
    });
  }

  Future<void> _pickPhoto() async {
    try {
      XFile? img;
      try {
        img = await _picker.pickImage(source: ImageSource.gallery);
      } catch (_) {
        img = await _picker.pickMedia();
      }
      if (img != null) {
        final bytes = await img.readAsBytes();
        setState(() {
          _avatarBytes = bytes;
          _avatarBase64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر اختيار الصورة: $e'), backgroundColor: WadiqColors.alert),
      );
    }
  }

  Future<void> _nextStep() async {
    if (_currentStep == 0) {
      if (_avatarBase64 == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("يرجى اختيار صورة مطلوبة أولاً"),
            backgroundColor: WadiqColors.alert,
          ),
        );
        return;
      }
      if (_nameController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("يرجى إدخال اسم ${widget.isChannel ? 'القناة' : 'المجموعة'} المطلوب"),
            backgroundColor: WadiqColors.alert,
          ),
        );
        return;
      }
      setState(() => _currentStep = 1);
    } else if (_currentStep == 1) {
      final username = _usernameController.text.replaceAll('@', '').trim().toLowerCase();
      if (username.isEmpty || username.length < 3) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("يرجى إدخال معرّف فريد لا يقل عن 3 أحرف"),
            backgroundColor: WadiqColors.alert,
          ),
        );
        return;
      }
      if (_isHandleAvailable == false) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("هذا المعرّف محجوز مسبقاً، يرجى اختيار معرّف آخر"),
            backgroundColor: WadiqColors.alert,
          ),
        );
        return;
      }
      setState(() => _isCheckingHandle = true);
      final localExists = ChatService.instance.getConversationById(widget.isChannel ? 'channel_$username' : 'group_$username') != null;
      bool remoteExists = localExists;
      if (!remoteExists) {
        try {
          final remote = await ChatService.instance.searchRemoteChannelsAndGroups(username);
          remoteExists = remote.any((c) => c.username.toLowerCase() == username);
          if (!remoteExists) {
            remoteExists = await WadiqApiService.instance.checkUserExists(username);
          }
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _isCheckingHandle = false;
        _isHandleAvailable = !remoteExists;
      });
      if (remoteExists) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("هذا المعرّف مستخدم بالفعل، يرجى اختيار معرّف آخر"),
            backgroundColor: WadiqColors.alert,
          ),
        );
        return;
      }
      setState(() => _currentStep = 2);
    } else {
      _create();
    }
  }

  void _create() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("اسم ${widget.isChannel ? 'القناة' : 'المجموعة'} مطلوب"),
          backgroundColor: WadiqColors.alert,
        ),
      );
      return;
    }
    final username = _usernameController.text.replaceAll('@', '').trim().toLowerCase();
    if (username.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("المعرّف مطلوب"),
          backgroundColor: WadiqColors.alert,
        ),
      );
      return;
    }
    final desc = _descController.text.trim(); // strictly empty if user left it empty (Point 16)

    setState(() => _isLoading = true);

    try {
      String? finalAvatarUrl = _avatarBase64;
      if (_avatarBase64 != null && _avatarBase64!.startsWith('data:image')) {
        final uploadedUrl = await WadiqApiService.instance.uploadBase64Image(
          _avatarBase64!,
          fileName: '${widget.isChannel ? "channel" : "group"}_${username}_avatar.jpg',
          ownerUsername: AuthService.instance.currentUser.username,
        );
        if (uploadedUrl != null) {
          finalAvatarUrl = uploadedUrl;
        }
      }

      await ChatService.instance.createOrOpenConversationAsync(
        name: name,
        username: username,
        isChannel: widget.isChannel,
        isGroup: !widget.isChannel,
        description: desc.isNotEmpty ? desc : null,
        avatarUrl: finalAvatarUrl,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("تم إنشاء ${widget.isChannel ? 'القناة' : 'المجموعة'} بنجاح!"),
          backgroundColor: const Color(0xFF759D80),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('StateError: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: WadiqColors.alert),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDarkMode;
    final bgColor = isDark ? const Color(0xFF081016) : Colors.white;
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF1C2A20);
    final sageColor = const Color(0xFF759D80);
    final subtitleColor = isDark ? const Color(0xFF8EA996) : const Color(0xFF4A6253);
    final borderColor = isDark ? const Color(0xFF334D40) : const Color(0xFFA5C4AF);
    final dividerColor = isDark ? const Color(0xFF16252C) : const Color(0xFFE5EDE7);

    final title = widget.isChannel ? "إنشاء قناة جديدة" : "إنشاء مجموعة جديدة";

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // Header: Title with Theme toggle and back support
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 12),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: primaryTextColor,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  if (Navigator.canPop(context) || _currentStep > 0)
                    Positioned(
                      right: 16,
                      child: GestureDetector(
                        onTap: () {
                          if (_currentStep > 0) {
                            setState(() => _currentStep--);
                          } else {
                            Navigator.of(context).maybePop();
                          }
                        },
                        child: Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: primaryTextColor.withOpacity(0.7),
                          size: 20,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Top subtle horizontal line
            Container(height: 1, color: dividerColor),

            const SizedBox(height: 22),

            // Stepper (3 Steps: صورة واسم -> المعرف والنبذة -> تأكيد)
            _buildStepper(isDark: isDark, sageColor: sageColor, subtitleColor: subtitleColor),

            const SizedBox(height: 18),

            // Step Content
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: _buildCurrentStepContent(isDark: isDark, sageColor: sageColor, borderColor: borderColor),
              ),
            ),

            // Bottom Button
            _buildBottomButton(isDark: isDark, sageColor: sageColor),
          ],
        ),
      ),
    );
  }

  // Stepper Widget with LTR direction to match Mockup (Step 1 Left, Step 2 Center, Step 3 Right)
  Widget _buildStepper({
    required bool isDark,
    required Color sageColor,
    required Color subtitleColor,
  }) {
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF1C2A20);
    final stepLabels = ["صورة واسم", "المعرف والنبذة", "تأكيد"];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              children: [
                // Step 0 Node
                _buildStepNode(stepIndex: 0, isDark: isDark, sageColor: sageColor),

                // Connecting Line 1
                Expanded(
                  child: Container(
                    height: 1.5,
                    color: isDark ? const Color(0xFF334D40) : const Color(0xFFA5C4AF),
                  ),
                ),

                // Step 1 Node
                _buildStepNode(stepIndex: 1, isDark: isDark, sageColor: sageColor),

                // Connecting Line 2
                Expanded(
                  child: Container(
                    height: 1.5,
                    color: isDark ? const Color(0xFF334D40) : const Color(0xFFA5C4AF),
                  ),
                ),

                // Step 2 Node
                _buildStepNode(stepIndex: 2, isDark: isDark, sageColor: sageColor),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Step Labels
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              children: [
                SizedBox(
                  width: 90,
                  child: Text(
                    stepLabels[0],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: primaryTextColor,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 100,
                  child: Text(
                    stepLabels[1],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: primaryTextColor,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 80,
                  child: Text(
                    stepLabels[2],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: primaryTextColor,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Step Subtitle ("الخطوة X من 3")
        Text(
          "الخطوة ${_currentStep + 1} من 3",
          style: TextStyle(
            color: subtitleColor,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            fontFamily: 'Cairo',
          ),
        ),
      ],
    );
  }

  Widget _buildStepNode({
    required int stepIndex,
    required bool isDark,
    required Color sageColor,
  }) {
    final isPassed = stepIndex < _currentStep;
    final isCurrent = stepIndex == _currentStep;

    const double size = 46;

    if (isPassed) {
      // In Step 3 (stepIndex 0 & 1), both show white checkmarks ✓
      // In Step 2 (stepIndex 0), shows solid sage without checkmark
      final showCheck = _currentStep == 2;
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: sageColor,
          shape: BoxShape.circle,
        ),
        child: showCheck
            ? const Center(child: Icon(Icons.check, color: Colors.white, size: 24))
            : null,
      );
    }

    if (isCurrent) {
      if (stepIndex == 0) {
        // Step 1 Active: Solid white in Dark mode, Solid sage in Light mode
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: isDark ? Colors.white : sageColor,
            shape: BoxShape.circle,
          ),
        );
      } else if (stepIndex == 1) {
        // Step 2 Active: Double concentric ring
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: sageColor,
              width: 1.6,
            ),
          ),
          child: Center(
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: sageColor,
                  width: 1.6,
                ),
              ),
            ),
          ),
        );
      } else {
        // Step 3 Active: Double concentric ring in Light mode, outline ring in Dark mode
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: sageColor,
              width: 1.6,
            ),
          ),
          child: !isDark
              ? Center(
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: sageColor,
                        width: 1.6,
                      ),
                    ),
                  ),
                )
              : null,
        );
      }
    }

    // Upcoming step: Single thin outline ring
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: isDark ? const Color(0xFF334D40) : const Color(0xFFA5C4AF),
          width: 1.6,
        ),
      ),
    );
  }

  Widget _buildCurrentStepContent({
    required bool isDark,
    required Color sageColor,
    required Color borderColor,
  }) {
    switch (_currentStep) {
      case 0:
        return _buildStep1(isDark: isDark, sageColor: sageColor, borderColor: borderColor);
      case 1:
        return _buildStep2(isDark: isDark, sageColor: sageColor, borderColor: borderColor);
      case 2:
      default:
        return _buildStep3(isDark: isDark, sageColor: sageColor, borderColor: borderColor);
    }
  }

  // Step 1: صورة واسم
  Widget _buildStep1({
    required bool isDark,
    required Color sageColor,
    required Color borderColor,
  }) {
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF1C2A20);

    return SingleChildScrollView(
      key: const ValueKey(0),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 28),

          // Big Avatar Circle
          Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                GestureDetector(
                  onTap: _pickPhoto,
                  child: Container(
                    width: 196,
                    height: 196,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: borderColor,
                        width: 1.8,
                      ),
                    ),
                    child: ClipOval(
                      child: _avatarBytes != null
                          ? Image.memory(
                              _avatarBytes!,
                              width: 196,
                              height: 196,
                              fit: BoxFit.cover,
                            )
                          : Center(
                              child: CustomPaint(
                                size: const Size(82, 70),
                                painter: MegaphonePainter(
                                  color: isDark ? Colors.white : sageColor,
                                  strokeWidth: 2.6,
                                ),
                              ),
                            ),
                    ),
                  ),
                ),

                // Camera + Badge at bottom-left
                Positioned(
                  bottom: 6,
                  left: 10,
                  child: GestureDetector(
                    onTap: _pickPhoto,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: sageColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark ? const Color(0xFF081016) : Colors.white,
                          width: 2.0,
                        ),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.add_a_photo_outlined,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // "اضغط لإضافة صورة"
          Text(
            "اضغط لإضافة صورة",
            style: TextStyle(
              color: primaryTextColor,
              fontSize: 16,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),

          const SizedBox(height: 32),

          // Name Input Box
          Container(
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor, width: 1.4),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                CustomPaint(
                  size: const Size(26, 22),
                  painter: MegaphonePainter(
                    color: isDark ? Colors.white.withOpacity(0.8) : sageColor,
                    strokeWidth: 1.8,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _nameController,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: primaryTextColor,
                      fontSize: 14,
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      hintText: widget.isChannel
                          ? "اسم القناة (مثل: قناة الرياضيات العامة)"
                          : "اسم المجموعة (مثل: قروب مناقشة الفيزياء)",
                      hintStyle: TextStyle(
                        color: isDark ? Colors.white.withOpacity(0.65) : const Color(0xFF6E8075),
                        fontSize: 13,
                        fontFamily: 'Cairo',
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  // Step 2: المعرف والنبذة
  Widget _buildStep2({
    required bool isDark,
    required Color sageColor,
    required Color borderColor,
  }) {
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF1C2A20);

    return SingleChildScrollView(
      key: const ValueKey(1),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 24),

          // Unique Handle Input Box
          Container(
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor, width: 1.4),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                Icon(
                  Icons.alternate_email_rounded,
                  color: isDark ? Colors.white.withOpacity(0.8) : sageColor,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _usernameController,
                    onChanged: _onHandleChanged,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      color: primaryTextColor,
                      fontSize: 14,
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      hintText: "المعرف الفريد (مثل: math_univ)",
                      hintStyle: TextStyle(
                        color: isDark ? Colors.white.withValues(alpha: 0.65) : const Color(0xFF6E8075),
                        fontSize: 13,
                        fontFamily: 'Cairo',
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                if (_isCheckingHandle)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else if (_isHandleAvailable == true)
                  const Text("متاح ✓", style: TextStyle(color: Color(0xFF1EE37E), fontSize: 12, fontWeight: FontWeight.bold))
                else if (_isHandleAvailable == false)
                  const Text("محجوز ✗", style: TextStyle(color: Color(0xFFEF4444), fontSize: 12, fontWeight: FontWeight.bold)),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Large Description Box (نبذة عن القناة والقوانين...)
          Container(
            height: 360,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor, width: 1.4),
            ),
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _descController,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              style: TextStyle(
                color: primaryTextColor,
                fontSize: 14,
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText: "نبذة عن القناة والقوانين...",
                hintStyle: TextStyle(
                  color: isDark ? Colors.white.withOpacity(0.65) : const Color(0xFF6E8075),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Cairo',
                ),
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // Step 3: تأكيد
  Widget _buildStep3({
    required bool isDark,
    required Color sageColor,
    required Color borderColor,
  }) {
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF1C2A20);
    final channelName = _nameController.text.trim().isNotEmpty
        ? _nameController.text.trim()
        : (widget.isChannel ? "قناة الرياضيات العامة" : "قروب الرياضيات العامة");
    final usernameText = _usernameController.text.trim().isNotEmpty
        ? _usernameController.text.trim().replaceAll('@', '')
        : "math_univ";
    final descText = _descController.text.trim().isNotEmpty
        ? _descController.text.trim()
        : "نبذة عن القناة والقوانين...";

    return SingleChildScrollView(
      key: const ValueKey(2),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 26),

          // Avatar Circle without Camera Badge
          Center(
            child: Container(
              width: 196,
              height: 196,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: borderColor,
                  width: 1.8,
                ),
              ),
              child: ClipOval(
                child: _avatarBase64 != null
                    ? Image.network(
                        _avatarBase64!,
                        fit: BoxFit.cover,
                      )
                    : Center(
                        child: CustomPaint(
                          size: const Size(82, 70),
                          painter: MegaphonePainter(
                            color: isDark ? Colors.white : sageColor,
                            strokeWidth: 2.6,
                          ),
                        ),
                      ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Channel Name
          Text(
            channelName,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: primaryTextColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),

          const SizedBox(height: 6),

          // Handle (@math_univ) with LTR text direction so @ is strictly on the left
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              "@$usernameText",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? const Color(0xFF8EA996) : const Color(0xFF4A6253),
                fontSize: 14,
                fontWeight: FontWeight.w600,
                fontFamily: 'Cairo',
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Description Card Box
          Container(
            width: double.infinity,
            height: 100,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor, width: 1.4),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            alignment: Alignment.center,
            child: Text(
              descText,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: primaryTextColor.withOpacity(0.9),
                fontSize: 14,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // Bottom Button
  Widget _buildBottomButton({
    required bool isDark,
    required Color sageColor,
  }) {
    final isLastStep = _currentStep == 2;
    final btnText = isLastStep ? "تأكيد وإنشاء القناة" : "التالي";
    final btnTextColor = isDark ? const Color(0xFF101C18) : Colors.white;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          onPressed: _isLoading ? null : _nextStep,
          style: ElevatedButton.styleFrom(
            backgroundColor: sageColor,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
            ),
          ),
          child: _isLoading
              ? SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(btnTextColor),
                  ),
                )
              : Text(
                  btnText,
                  style: TextStyle(
                    color: btnTextColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
        ),
      ),
    );
  }
}
