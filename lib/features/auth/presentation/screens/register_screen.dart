import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/wadiq_api_service.dart';
import '../../../shell/presentation/screens/main_shell_screen.dart';
import 'login_screen.dart';

/// Global session theme state so theme transfers seamlessly across auth screens
class AuthSessionTheme {
  static bool isDarkMode = true;
}

class RegisterScreen extends StatefulWidget {
  final bool? initialDarkMode;
  final int? initialStep;

  const RegisterScreen({
    super.key,
    this.initialDarkMode,
    this.initialStep,
  });

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  int _currentStep = 1;
  late bool _isDarkMode;
  bool _obscurePassword = true;
  bool _isLoading = false;
  String _selectedRole = 'طالب';

  Uint8List? _avatarBytes;
  String? _avatarBase64;

  final List<String> _presetAvatars = const [
    'https://api.dicebear.com/7.x/bottts/png?seed=WadiqStudent1',
    'https://api.dicebear.com/7.x/bottts/png?seed=WadiqStudent2',
    'https://api.dicebear.com/7.x/bottts/png?seed=WadiqStudent3',
    'https://api.dicebear.com/7.x/bottts/png?seed=WadiqStudent4',
    'https://api.dicebear.com/7.x/bottts/png?seed=WadiqStudent5',
    'https://api.dicebear.com/7.x/bottts/png?seed=WadiqStudent6',
  ];

  @override
  void initState() {
    super.initState();
    final themeParam = Uri.base.queryParameters['theme'];
    final stepParam = Uri.base.queryParameters['step'];

    if (widget.initialDarkMode != null) {
      _isDarkMode = widget.initialDarkMode!;
    } else if (themeParam == 'light') {
      _isDarkMode = false;
    } else if (themeParam == 'dark') {
      _isDarkMode = true;
    } else {
      _isDarkMode = AuthSessionTheme.isDarkMode;
    }

    AuthSessionTheme.isDarkMode = _isDarkMode;

    if (widget.initialStep != null && widget.initialStep! >= 1 && widget.initialStep! <= 3) {
      _currentStep = widget.initialStep!;
    } else if (stepParam != null) {
      final parsed = int.tryParse(stepParam);
      if (parsed != null && parsed >= 1 && parsed <= 3) {
        _currentStep = parsed;
      }
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _toggleTheme() {
    setState(() {
      _isDarkMode = !_isDarkMode;
      AuthSessionTheme.isDarkMode = _isDarkMode;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1000),
        backgroundColor: _isDarkMode ? const Color(0xFF141920) : const Color(0xFFE8EFE9),
        content: Text(
          _isDarkMode ? "تم التبديل إلى الوضع الليلي 🌙 (Dark Mode)" : "تم التبديل إلى الوضع النهاري ☀️ (Light Mode)",
          style: TextStyle(
            color: _isDarkMode ? Colors.white : const Color(0xFF1C261F),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Future<void> _pickAvatarFromGallery() async {
    try {
      XFile? img;
      try {
        img = await _picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 512,
          maxHeight: 512,
          imageQuality: 80,
        );
      } catch (_) {
        img = await _picker.pickMedia();
      }
      if (img != null) {
        final bytes = await img.readAsBytes();
        setState(() {
          _avatarBytes = bytes;
          _avatarBase64 = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        });
        if (mounted) Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تعذر فتح المعرض: $e. يمكنك اختيار شخصية رمزية جاهزة أدناه.'),
            backgroundColor: const Color(0xFFD32F2F),
          ),
        );
      }
    }
  }

  void _showAvatarOptionsModal() {
    final bgColor = _isDarkMode ? const Color(0xFF0F151B) : Colors.white;
    final textColor = _isDarkMode ? Colors.white : const Color(0xFF1C261F);
    final cardBg = _isDarkMode ? const Color(0xFF161F26) : const Color(0xFFF0F4F1);
    final sageColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF628069);

    showModalBottomSheet(
      context: context,
      backgroundColor: bgColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("اختيار صورة للملف الشخصي", style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 16)),
                IconButton(
                  icon: Icon(Icons.close, color: textColor.withOpacity(0.7)),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: sageColor.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.photo_library_outlined, color: sageColor),
              ),
              title: Text("اختيار صورة من هاتفك / حاسوبك", style: TextStyle(color: textColor, fontWeight: FontWeight.w600)),
              subtitle: Text("من المعرض أو الملفات المحفوظة", style: TextStyle(color: textColor.withOpacity(0.6), fontSize: 12)),
              onTap: _pickAvatarFromGallery,
            ),
            Divider(color: textColor.withOpacity(0.1), height: 28),
            Text("أو اختر شخصية رمزية جاهزة بنقرة واحدة:", style: TextStyle(color: textColor.withOpacity(0.8), fontSize: 13)),
            const SizedBox(height: 12),
            SizedBox(
              height: 70,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _presetAvatars.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, i) {
                  final url = _presetAvatars[i];
                  final isSelected = _avatarBase64 == url;
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _avatarBytes = null;
                        _avatarBase64 = url;
                      });
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected ? sageColor : cardBg,
                          width: isSelected ? 2.5 : 1.2,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.network(
                        url,
                        fit: BoxFit.cover,
                        loadingBuilder: (_, child, progress) => progress == null ? child : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        errorBuilder: (_, __, ___) => Icon(Icons.person, color: sageColor),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _nextStep() {
    if (_currentStep == 1) {
      final fullName = _fullNameController.text.trim();
      final username = _usernameController.text.replaceAll('@', '').trim();
      final email = _emailController.text.trim();
      final password = _passwordController.text.trim();

      if (fullName.isEmpty || username.isEmpty || email.isEmpty || password.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("يرجى ملء جميع الحقول المطلوبة للمتابعة."),
            backgroundColor: Color(0xFFD32F2F),
          ),
        );
        return;
      }

      if (!AuthService.isPasswordStrong(password)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("كلمة المرور يجب أن تتكون من 6 خانات وتجمع بين الحروف والأرقام."),
            backgroundColor: Color(0xFFD32F2F),
          ),
        );
        return;
      }

      setState(() => _currentStep = 2);
    } else if (_currentStep == 2) {
      setState(() => _currentStep = 3);
    }
  }

  void _previousStep() {
    if (_currentStep > 1) {
      setState(() => _currentStep -= 1);
    }
  }

  void _register() async {
    final fullName = _fullNameController.text.trim();
    final username = _usernameController.text.replaceAll('@', '').trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (_avatarBase64 == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("يرجى اختيار صورة للملف الشخصي لإتمام إنشاء الحساب 📷"),
          backgroundColor: Color(0xFFD32F2F),
        ),
      );
      return;
    }

    if (fullName.isEmpty || username.isEmpty || email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("يرجى ملء جميع البيانات في الخطوات السابقة"),
          backgroundColor: Color(0xFFD32F2F),
        ),
      );
      setState(() => _currentStep = 1);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final initialAvatarUrl = _avatarBase64!;
      final rawBytesToUpload = _avatarBytes;
      final targetUsername = username;

      final success = await AuthService.instance.register(
        fullName: fullName,
        username: username,
        email: email,
        password: password,
        role: _selectedRole,
        avatarUrl: initialAvatarUrl,
      );

      if (!mounted) return;
      if (!success) throw StateError('تعذر إنشاء الحساب.');

      if (rawBytesToUpload != null) {
        Future(() async {
          try {
            final uploadResult = await WadiqApiService.instance.uploadBinary(
              rawBytesToUpload,
              fileName: 'avatar_${targetUsername}_${DateTime.now().millisecondsSinceEpoch}.jpg',
              category: 'avatar',
              mimeType: 'image/jpeg',
              ownerUsername: targetUsername,
            );
            if (uploadResult != null && uploadResult.url.isNotEmpty) {
              await WadiqApiService.instance.updateUserAvatar(uploadResult.url);
              await AuthService.instance.updateAvatar(uploadResult.url);
            }
          } catch (bgErr) {
            debugPrint('[Register] Background avatar upload note: $bgErr');
          }
        });
      }

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainShellScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('StateError: ', '').replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Exact Theme Colors from Mockups
    final bgColor = _isDarkMode ? const Color(0xFF070C11) : const Color(0xFFFFFFFF);
    final titleColor = _isDarkMode ? const Color(0xFFFFFFFF) : const Color(0xFF1C261F);
    final subtitleColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF587661);
    final sageColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF75967E);
    final fieldBorder = _isDarkMode ? const Color(0xFF384B3E) : const Color(0xFF96AC9D);
    final fieldBg = _isDarkMode ? const Color(0xFF0C141A) : const Color(0xFFFFFFFF);
    final fieldText = _isDarkMode ? Colors.white : const Color(0xFF1C261F);
    final fieldHint = _isDarkMode ? const Color(0xFF7A9682) : const Color(0xFF6B8A74);
    final iconColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF628069);
    final dividerLine = _isDarkMode ? const Color(0xFF2A3A2F) : const Color(0xFFCBD9CF);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Top Navigation & Theme Toggle Bar
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (Navigator.canPop(context))
                          IconButton(
                            icon: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: titleColor,
                              size: 20,
                            ),
                            onPressed: () => Navigator.pop(context),
                          )
                        else
                          const SizedBox(width: 40),
                        // Theme Switch Button (Sun / Moon)
                        InkWell(
                          onTap: _toggleTheme,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: _isDarkMode ? const Color(0xFF161F26) : const Color(0xFFEFF4F0),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: _isDarkMode ? const Color(0xFF384B3E) : const Color(0xFFCBD9CF),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _isDarkMode ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                                  color: sageColor,
                                  size: 18,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _isDarkMode ? "الوضع الليلي 🌙" : "الوضع النهاري ☀️",
                                  style: TextStyle(
                                    color: titleColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 1. Header Section (Tap subtitle to toggle Day/Night mode seamlessly)
                  GestureDetector(
                    onTap: _toggleTheme,
                    child: Text(
                      "إنشاء حساب جديد",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _isDarkMode ? Colors.white.withOpacity(0.9) : const Color(0xFF1C261F),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "انضم إلى مجتمع ودق",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: titleColor,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "أنشئ حسابك الأكاديمي وشارك المعرفة مع زملائك",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: subtitleColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),

                  const SizedBox(height: 28),

                  // 2. Stepper Indicator Bar (1. المعلومات, 2. نوع الحساب, 3. الصورة)
                  _buildStepperBar(sageColor, fieldBorder, dividerLine, titleColor),

                  const SizedBox(height: 28),

                  // 3. Section Title with Stylized Line
                  _buildSectionTitle(dividerLine),

                  const SizedBox(height: 20),

                  // 4. Step Content Switcher
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: _buildCurrentStepContent(
                      fieldBg: fieldBg,
                      fieldBorder: fieldBorder,
                      fieldText: fieldText,
                      fieldHint: fieldHint,
                      iconColor: iconColor,
                      sageColor: sageColor,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 5. Action Buttons (التالي / السابق / تأكيد وإنشاء الحساب)
                  _buildActionButtons(sageColor, fieldBorder),

                  const SizedBox(height: 24),

                  // 6. Footer: لديك حساب بالفعل؟ تسجيل الدخول.
                  _buildFooterLink(subtitleColor),

                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // Stepper Bar
  // ---------------------------------------------------------
  Widget _buildStepperBar(Color sageColor, Color borderColor, Color lineColor, Color titleColor) {
    return SizedBox(
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Connecting Line between circles
          Positioned(
            top: 24,
            left: 50,
            right: 50,
            child: Container(
              height: 1.5,
              color: lineColor,
            ),
          ),

          // 3 Step Nodes (Always Left to Right: 1. المعلومات, 2. نوع الحساب, 3. الصورة)
          Row(
            textDirection: TextDirection.ltr,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Step 1: المعلومات
              _buildStepNode(
                stepIndex: 1,
                title: "المعلومات",
                sageColor: sageColor,
                borderColor: borderColor,
              ),

              // Step 2: نوع الحساب
              _buildStepNode(
                stepIndex: 2,
                title: "نوع الحساب",
                sageColor: sageColor,
                borderColor: borderColor,
              ),

              // Step 3: الصورة
              _buildStepNode(
                stepIndex: 3,
                title: "الصورة",
                sageColor: sageColor,
                borderColor: borderColor,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepNode({
    required int stepIndex,
    required String title,
    required Color sageColor,
    required Color borderColor,
  }) {
    final isPassed = _currentStep > stepIndex;
    final isCurrent = _currentStep == stepIndex;

    Color circleBg;
    Border? circleBorder;
    Widget insideWidget;

    if (isPassed) {
      circleBg = sageColor;
      circleBorder = null;
      insideWidget = const Icon(Icons.check_rounded, color: Colors.white, size: 24);
    } else if (isCurrent && stepIndex == 1) {
      circleBg = sageColor;
      circleBorder = null;
      insideWidget = Text(
        "$stepIndex",
        style: TextStyle(
          color: _isDarkMode ? const Color(0xFF070C11) : Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      );
    } else {
      circleBg = Colors.transparent;
      circleBorder = Border.all(
        color: isCurrent ? sageColor : borderColor,
        width: 1.6,
      );
      insideWidget = Text(
        "$stepIndex",
        style: TextStyle(
          color: isCurrent ? sageColor : (_isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF75967E)),
          fontSize: 18,
          fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600,
        ),
      );
    }

    return GestureDetector(
      onTap: () {
        if (stepIndex <= _currentStep) {
          setState(() => _currentStep = stepIndex);
        }
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: circleBg,
              shape: BoxShape.circle,
              border: circleBorder,
            ),
            alignment: Alignment.center,
            child: insideWidget,
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              color: _isDarkMode
                  ? (isCurrent ? Colors.white : const Color(0xFF8AA890))
                  : (isCurrent ? const Color(0xFF1C261F) : const Color(0xFF587661)),
              fontSize: 12.5,
              fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // Section Title with Stylized Line
  // ---------------------------------------------------------
  Widget _buildSectionTitle(Color dividerLine) {
    String text;
    if (_currentStep == 1) {
      text = "معلومات الحساب:";
    } else if (_currentStep == 2) {
      text = "نوع الحساب:";
    } else {
      text = "صورة الحساب:";
    }

    final textColor = _isDarkMode ? const Color(0xFF9AB0A2) : const Color(0xFF2D4033);

    return Row(
      textDirection: TextDirection.rtl,
      children: [
        Text(
          text,
          style: TextStyle(
            color: textColor,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Row(
            children: [
              Icon(Icons.arrow_left, size: 16, color: textColor.withOpacity(0.6)),
              Expanded(
                child: Container(
                  height: 1.2,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        textColor.withOpacity(0.5),
                        textColor.withOpacity(0.05),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------
  // Step Content Switcher
  // ---------------------------------------------------------
  Widget _buildCurrentStepContent({
    required Color fieldBg,
    required Color fieldBorder,
    required Color fieldText,
    required Color fieldHint,
    required Color iconColor,
    required Color sageColor,
  }) {
    switch (_currentStep) {
      case 1:
        return _buildStep1Fields(
          fieldBg: fieldBg,
          fieldBorder: fieldBorder,
          fieldText: fieldText,
          fieldHint: fieldHint,
          iconColor: iconColor,
        );
      case 2:
        return _buildStep2RoleCards(sageColor);
      case 3:
      default:
        return _buildStep3AvatarPicker(sageColor);
    }
  }

  // ---------------------------------------------------------
  // Step 1: Input Fields
  // ---------------------------------------------------------
  Widget _buildStep1Fields({
    required Color fieldBg,
    required Color fieldBorder,
    required Color fieldText,
    required Color fieldHint,
    required Color iconColor,
  }) {
    return Column(
      key: const ValueKey(1),
      children: [
        // 1. Full Name
        _buildCapsuleField(
          controller: _fullNameController,
          hint: "الاسم الكامل (أي اسم تختاره)",
          icon: Icons.person_outline,
          fieldBg: fieldBg,
          fieldBorder: fieldBorder,
          fieldText: fieldText,
          fieldHint: fieldHint,
          iconColor: iconColor,
        ),
        const SizedBox(height: 14),

        // 2. Username
        _buildCapsuleField(
          controller: _usernameController,
          hint: "اسم المستخدم (Username) فريد",
          icon: Icons.alternate_email,
          fieldBg: fieldBg,
          fieldBorder: fieldBorder,
          fieldText: fieldText,
          fieldHint: fieldHint,
          iconColor: iconColor,
        ),
        const SizedBox(height: 14),

        // 3. Email
        _buildCapsuleField(
          controller: _emailController,
          hint: "البريد الإلكتروني",
          icon: Icons.mail_outline,
          keyboardType: TextInputType.emailAddress,
          fieldBg: fieldBg,
          fieldBorder: fieldBorder,
          fieldText: fieldText,
          fieldHint: fieldHint,
          iconColor: iconColor,
        ),
        const SizedBox(height: 14),

        // 4. Password (with Lock and Eye icons placed on the RIGHT as shown in images)
        Container(
          height: 54,
          decoration: BoxDecoration(
            color: fieldBg,
            borderRadius: BorderRadius.circular(27),
            border: Border.all(color: fieldBorder, width: 1.4),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            textDirection: TextDirection.rtl,
            children: [
              // Lock outline icon on the right
              Icon(Icons.lock_outline, color: iconColor, size: 20),
              
              // Eye toggle icon placed right next to the lock on the right side
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => setState(() => _obscurePassword = !_obscurePassword),
                child: Icon(
                  _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  color: iconColor,
                  size: 20,
                ),
              ),

              const SizedBox(width: 12),

              // Text input in middle
              Expanded(
                child: TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  textAlign: TextAlign.right,
                  style: TextStyle(color: fieldText, fontSize: 14, fontWeight: FontWeight.w500),
                  decoration: InputDecoration(
                    hintText: "كلمة المرور القوية",
                    hintStyle: TextStyle(color: fieldHint, fontSize: 13, fontWeight: FontWeight.normal),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        // Password requirement rule
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            "شرط: يجب أن تحتوي كلمة المرور على 6 خانات وتجمع بين الحروف والأرقام.",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: _isDarkMode ? const Color(0xFF7A9682) : const Color(0xFF495E4F),
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCapsuleField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    required Color fieldBg,
    required Color fieldBorder,
    required Color fieldText,
    required Color fieldHint,
    required Color iconColor,
  }) {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: fieldBg,
        borderRadius: BorderRadius.circular(27),
        border: Border.all(color: fieldBorder, width: 1.4),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          // Icon on the right
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(width: 12),

          // Text Field
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: keyboardType,
              textAlign: TextAlign.right,
              style: TextStyle(color: fieldText, fontSize: 14, fontWeight: FontWeight.w500),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(color: fieldHint, fontSize: 13, fontWeight: FontWeight.normal),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // Step 2: Role Selection Cards
  // ---------------------------------------------------------
  Widget _buildStep2RoleCards(Color sageColor) {
    final isStudent = _selectedRole == 'طالب';

    return Row(
      key: const ValueKey(2),
      textDirection: TextDirection.ltr,
      children: [
        // Left Card: حساب أستاذ (Coming soon with exact easel icon)
        Expanded(
          child: GestureDetector(
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  duration: const Duration(seconds: 2),
                  backgroundColor: _isDarkMode ? const Color(0xFF141920) : const Color(0xFFE8EFE9),
                  content: Text(
                    "حساب الأستاذ سيكون متاحاً قريباً للكادر التدريسي المعتمد 🎓",
                    style: TextStyle(color: _isDarkMode ? Colors.white : const Color(0xFF1C261F)),
                  ),
                ),
              );
            },
            child: Container(
              height: 200,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _isDarkMode ? const Color(0xFF0C141A) : const Color(0xFFF8FAF8),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _isDarkMode ? const Color(0xFF233027) : const Color(0xFFD4E0D7),
                  width: 1.4,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Coming soon badge
                  Align(
                    alignment: Alignment.topRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _isDarkMode ? const Color(0xFF1C2920) : const Color(0xFFE2EBE4),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        "قريباً",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF587661),
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),

                  // Exact Presentation Easel Icon from Mockup
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: CustomPaint(
                      painter: EaselIconPainter(
                        color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF75967E),
                        strokeWidth: 2.2,
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),
                  Text(
                    "حساب أستاذ",
                    style: TextStyle(
                      color: _isDarkMode ? Colors.white : const Color(0xFF1C261F),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "للكادر التدريسي المعتمد",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _isDarkMode ? const Color(0xFF789080) : const Color(0xFF708A78),
                      fontSize: 11,
                    ),
                  ),
                  const Spacer(),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(width: 14),

        // Right Card: حساب طالب (Active & Selected with graduation cap)
        Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _selectedRole = 'طالب'),
            child: Container(
              height: 200,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _isDarkMode ? const Color(0xFF0C141A) : const Color(0xFFFFFFFF),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isStudent ? sageColor : (_isDarkMode ? const Color(0xFF233027) : const Color(0xFFD4E0D7)),
                  width: isStudent ? 2.0 : 1.4,
                ),
                boxShadow: isStudent
                    ? [
                        BoxShadow(
                          color: sageColor.withOpacity(_isDarkMode ? 0.35 : 0.25),
                          blurRadius: 16,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 18),
                  Icon(
                    Icons.school_rounded,
                    size: 46,
                    color: sageColor,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    "حساب طالب",
                    style: TextStyle(
                      color: _isDarkMode ? sageColor : const Color(0xFF1C261F),
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "للدراسة والتفاعل الأكاديمي",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _isDarkMode ? const Color(0xFF9AB0A2) : const Color(0xFF587661),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------
  // Step 3: Avatar Picker
  // ---------------------------------------------------------
  Widget _buildStep3AvatarPicker(Color sageColor) {
    return Column(
      key: const ValueKey(3),
      children: [
        const SizedBox(height: 10),
        Center(
          child: GestureDetector(
            onTap: _showAvatarOptionsModal,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Circular Avatar Container
                Container(
                  width: 170,
                  height: 170,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isDarkMode ? const Color(0xFF132019) : const Color(0xFFEFF5F1),
                    border: Border.all(
                      color: _isDarkMode ? const Color(0xFF2E4235) : const Color(0xFFC2D4C7),
                      width: 3.0,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _buildAvatarInside(sageColor),
                ),

                // Floating Camera Badge Button on Bottom Right
                Positioned(
                  bottom: 6,
                  right: 4,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.18),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.add_a_photo_rounded,
                      color: _isDarkMode ? const Color(0xFF2D4033) : const Color(0xFF628069),
                      size: 26,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 20),

        // Text below avatar
        GestureDetector(
          onTap: _showAvatarOptionsModal,
          child: Column(
            children: [
              Text(
                "اضغط لاختيار صورة الحساب (مطلوبة)",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _isDarkMode ? Colors.white : const Color(0xFF1C261F),
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "اختر صورة واضحة تمثلك.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF587661),
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildAvatarInside(Color sageColor) {
    if (_avatarBytes != null) {
      return Image.memory(
        _avatarBytes!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Icon(Icons.person_rounded, size: 90, color: sageColor),
      );
    }
    if (_avatarBase64 != null) {
      if (_avatarBase64!.startsWith('data:image')) {
        try {
          final comma = _avatarBase64!.indexOf(',');
          final base64Data = comma != -1 ? _avatarBase64!.substring(comma + 1) : _avatarBase64!;
          final bytes = base64Decode(base64Data);
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Icon(Icons.person_rounded, size: 90, color: sageColor),
          );
        } catch (_) {}
      }
      return Image.network(
        _avatarBase64!,
        fit: BoxFit.cover,
        loadingBuilder: (_, child, progress) => progress == null ? child : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        errorBuilder: (_, __, ___) => Icon(Icons.person_rounded, size: 90, color: sageColor),
      );
    }

    // Default placeholder silhouette
    return Center(
      child: Icon(
        Icons.person_rounded,
        size: 110,
        color: _isDarkMode ? const Color(0xFF455E4E) : const Color(0xFF7D9B89),
      ),
    );
  }

  // ---------------------------------------------------------
  // Action Buttons (التالي / السابق / تأكيد وإنشاء الحساب)
  // ---------------------------------------------------------
  Widget _buildActionButtons(Color sageColor, Color fieldBorder) {
    if (_currentStep == 1) {
      final isSolid = !_isDarkMode;

      return SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: isSolid ? sageColor : Colors.transparent,
            foregroundColor: isSolid ? Colors.white : sageColor,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
              side: isSolid ? BorderSide.none : BorderSide(color: fieldBorder, width: 1.4),
            ),
          ),
          onPressed: _nextStep,
          child: const Text(
            "التالي",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }

    if (_currentStep == 2) {
      return Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: sageColor,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                  side: BorderSide(color: fieldBorder, width: 1.4),
                ),
              ),
              onPressed: _nextStep,
              child: const Text(
                "التالي",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: sageColor,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                  side: BorderSide(color: fieldBorder, width: 1.4),
                ),
              ),
              onPressed: _previousStep,
              child: const Text(
                "السابق",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      );
    }

    final isConfirmSolid = !_isDarkMode;

    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isConfirmSolid ? sageColor : Colors.transparent,
              foregroundColor: isConfirmSolid ? Colors.white : sageColor,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
                side: isConfirmSolid ? BorderSide.none : BorderSide(color: fieldBorder, width: 1.4),
              ),
            ),
            onPressed: _isLoading ? null : _register,
            child: _isLoading
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: isConfirmSolid ? Colors.white : sageColor,
                    ),
                  )
                : const Text(
                    "تأكيد وإنشاء الحساب",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: sageColor,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26),
                side: BorderSide(color: fieldBorder, width: 1.4),
              ),
            ),
            onPressed: _previousStep,
            child: const Text(
              "السابق",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------
  // Footer: لديك حساب بالفعل؟ تسجيل الدخول.
  // ---------------------------------------------------------
  Widget _buildFooterLink(Color subtitleColor) {
    return Column(
      children: [
        Text(
          "لديك حساب بالفعل؟",
          style: TextStyle(
            color: _isDarkMode ? Colors.white70 : const Color(0xFF1C261F),
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        GestureDetector(
          onTap: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => LoginScreen(initialDarkMode: _isDarkMode),
                ),
              );
            }
          },
          child: Text(
            "تسجيل الدخول.",
            style: TextStyle(
              color: subtitleColor,
              fontSize: 14,
              fontWeight: FontWeight.bold,
              decoration: TextDecoration.underline,
              decorationColor: subtitleColor,
            ),
          ),
        ),
      ],
    );
  }
}

/// Custom painter for the exact Presentation Whiteboard/Easel icon
class EaselIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const EaselIconPainter({
    required this.color,
    this.strokeWidth = 2.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Board rectangle
    final boardRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * 0.16, size.height * 0.15, size.width * 0.68, size.height * 0.48),
      const Radius.circular(3),
    );
    canvas.drawRRect(boardRect, paint);

    // Top knob/clip
    canvas.drawLine(
      Offset(size.width * 0.45, size.height * 0.15),
      Offset(size.width * 0.45, size.height * 0.08),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.55, size.height * 0.15),
      Offset(size.width * 0.55, size.height * 0.08),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.45, size.height * 0.08),
      Offset(size.width * 0.55, size.height * 0.08),
      paint,
    );

    // Chart curve inside the board
    final curvePath = Path();
    curvePath.moveTo(size.width * 0.26, size.height * 0.44);
    curvePath.cubicTo(
      size.width * 0.38, size.height * 0.48,
      size.width * 0.45, size.height * 0.28,
      size.width * 0.58, size.height * 0.32,
    );
    curvePath.lineTo(size.width * 0.72, size.height * 0.25);
    canvas.drawPath(curvePath, paint);

    // Horizontal bottom tray under the board
    canvas.drawLine(
      Offset(size.width * 0.20, size.height * 0.63),
      Offset(size.width * 0.80, size.height * 0.63),
      paint,
    );

    // Tripod legs:
    // Left leg
    canvas.drawLine(
      Offset(size.width * 0.30, size.height * 0.63),
      Offset(size.width * 0.18, size.height * 0.94),
      paint,
    );
    // Right leg
    canvas.drawLine(
      Offset(size.width * 0.70, size.height * 0.63),
      Offset(size.width * 0.82, size.height * 0.94),
      paint,
    );
    // Center leg
    canvas.drawLine(
      Offset(size.width * 0.50, size.height * 0.63),
      Offset(size.width * 0.50, size.height * 0.86),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant EaselIconPainter oldDelegate) =>
      color != oldDelegate.color || strokeWidth != oldDelegate.strokeWidth;
}
