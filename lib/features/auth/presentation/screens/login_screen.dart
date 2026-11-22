import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/auth_service.dart';
import 'register_screen.dart';
import '../../../shell/presentation/screens/main_shell_screen.dart';

class LoginScreen extends StatefulWidget {
  final bool? initialDarkMode;
  const LoginScreen({super.key, this.initialDarkMode});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  late bool _isDarkMode;

  @override
  void initState() {
    super.initState();
    // Support URL param ?theme=light or ?theme=dark
    final themeParam = Uri.base.queryParameters['theme'];
    if (widget.initialDarkMode != null) {
      _isDarkMode = widget.initialDarkMode!;
    } else if (themeParam == 'light') {
      _isDarkMode = false;
    } else {
      _isDarkMode = true; // Dark mode default as requested
    }
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _login() async {
    final identifier = _identifierController.text.trim();
    final password = _passwordController.text.trim();

    if (identifier.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("يرجى إدخال اسم المستخدم/البريد الإلكتروني وكلمة المرور"),
          backgroundColor: _isDarkMode ? const Color(0xFF2A1515) : const Color(0xFFD32F2F),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final success = await AuthService.instance.login(
        usernameOrEmail: identifier,
        password: password,
      );

      if (!mounted) return;
      if (!success) throw StateError('تعذر تسجيل الدخول.');

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainShellScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      final errorMsg = e.toString().replaceFirst('StateError: ', '').replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMsg),
          backgroundColor: const Color(0xFFD32F2F),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _toggleTheme() {
    setState(() {
      _isDarkMode = !_isDarkMode;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1200),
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

  void _showAppearanceMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _isDarkMode ? const Color(0xFF0F151B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: _isDarkMode ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                "إعدادات المظهر (UI Theme)",
                style: TextStyle(
                  color: _isDarkMode ? Colors.white : const Color(0xFF1C261F),
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 18),
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                tileColor: _isDarkMode ? const Color(0xFF161F26) : const Color(0xFFF0F4F1),
                leading: Icon(
                  _isDarkMode ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                  color: _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF628069),
                ),
                title: Text(
                  _isDarkMode ? "الوضع الحالي: ليلي (Dark)" : "الوضع الحالي: نهاري (Light)",
                  style: TextStyle(
                    color: _isDarkMode ? Colors.white : const Color(0xFF1C261F),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: Switch(
                  value: _isDarkMode,
                  activeColor: const Color(0xFF8AA890),
                  onChanged: (val) {
                    Navigator.pop(ctx);
                    setState(() => _isDarkMode = val);
                  },
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _toggleTheme();
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  void _showForgotPasswordDialog() {
    final identifierController = TextEditingController(text: _identifierController.text);
    final codeController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();

    int step = 1;
    bool isProcessing = false;
    String generatedCode = '';
    String verifiedUsername = '';

    final dialogBg = _isDarkMode ? const Color(0xFF0F151B) : Colors.white;
    final dialogFieldBg = _isDarkMode ? const Color(0xFF161F26) : const Color(0xFFF3F6F4);
    final sageColor = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF628069);
    final textColor = _isDarkMode ? Colors.white : const Color(0xFF1C261F);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: dialogBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: [
              Icon(Icons.shield_outlined, color: sageColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  step == 1
                      ? "التحقق من هوية الحساب"
                      : (step == 2 ? "إدخال رمز الأمان (OTP)" : "تعيين كلمة المرور الجديدة"),
                  style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (step == 1) ...[
                  Text(
                    "لحماية حسابك، أدخل اسم المستخدم أو البريد المسجل لإرسال رمز أمان رسمي:",
                    style: TextStyle(color: textColor.withOpacity(0.7), fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    decoration: BoxDecoration(
                      color: dialogFieldBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: sageColor.withOpacity(0.3)),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: TextField(
                      controller: identifierController,
                      style: TextStyle(color: textColor, fontSize: 14),
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.person_outline, color: sageColor, size: 20),
                        hintText: "example@email.com",
                        hintStyle: TextStyle(color: textColor.withOpacity(0.4), fontSize: 13),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ] else if (step == 2) ...[
                  Text(
                    "أدخل رمز التحقق المكون من 6 أرقام لتأكيد ملكيتك للحساب:",
                    style: TextStyle(color: textColor.withOpacity(0.7), fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: sageColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: sageColor.withOpacity(0.4)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.mark_email_read_outlined, color: sageColor, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            "رمز الأمان المرسل: $generatedCode (صالح لمدة 10 دقائق)",
                            style: TextStyle(color: sageColor, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    decoration: BoxDecoration(
                      color: dialogFieldBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: sageColor.withOpacity(0.3)),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: TextField(
                      controller: codeController,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: textColor, fontSize: 20, letterSpacing: 8, fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        hintText: "• • • • • •",
                        hintStyle: TextStyle(color: textColor.withOpacity(0.3), fontSize: 20, letterSpacing: 4),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ] else ...[
                  Text(
                    "تم إثبات هويتك بنجاح! أدخل كلمة المرور الجديدة لحسابك وقم بتأكيدها:",
                    style: TextStyle(color: textColor.withOpacity(0.7), fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    decoration: BoxDecoration(
                      color: dialogFieldBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: sageColor.withOpacity(0.3)),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: TextField(
                      controller: newPasswordController,
                      obscureText: true,
                      style: TextStyle(color: textColor, fontSize: 14),
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.lock_outline, color: sageColor, size: 20),
                        hintText: "كلمة المرور الجديدة",
                        hintStyle: TextStyle(color: textColor.withOpacity(0.4), fontSize: 13),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: dialogFieldBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: sageColor.withOpacity(0.3)),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: TextField(
                      controller: confirmPasswordController,
                      obscureText: true,
                      style: TextStyle(color: textColor, fontSize: 14),
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.lock_reset, color: sageColor, size: 20),
                        hintText: "تأكيد كلمة المرور الجديدة",
                        hintStyle: TextStyle(color: textColor.withOpacity(0.4), fontSize: 13),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isProcessing ? null : () => Navigator.pop(ctx),
              child: Text("إلغاء", style: TextStyle(color: textColor.withOpacity(0.6))),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: sageColor,
                foregroundColor: _isDarkMode ? Colors.black : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: isProcessing
                  ? null
                  : () async {
                      if (step == 1) {
                        final id = identifierController.text.trim();
                        if (id.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('يرجى إدخال اسم المستخدم أو البريد الإلكتروني')),
                          );
                          return;
                        }
                        setDialogState(() => isProcessing = true);
                        try {
                          final code = await AuthService.instance.requestPasswordResetCode(id);
                          setDialogState(() {
                            isProcessing = false;
                            generatedCode = code;
                            verifiedUsername = id.replaceAll('@', '');
                            step = 2;
                          });
                        } catch (err) {
                          setDialogState(() => isProcessing = false);
                          final msg = err.toString().replaceFirst('StateError: ', '');
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(msg), backgroundColor: const Color(0xFFD32F2F)),
                          );
                        }
                      } else if (step == 2) {
                        final enteredCode = codeController.text.trim();
                        final isValid = AuthService.instance.verifyResetCode(verifiedUsername, enteredCode);
                        if (!isValid) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('رمز التحقق غير صحيح، يرجى التأكد من الرمز.'),
                              backgroundColor: Color(0xFFD32F2F),
                            ),
                          );
                          return;
                        }
                        setDialogState(() => step = 3);
                      } else {
                        final p1 = newPasswordController.text.trim();
                        final p2 = confirmPasswordController.text.trim();
                        if (p1.isEmpty || p2.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('يرجى إدخال كلمة المرور وتأكيدها.')),
                          );
                          return;
                        }
                        if (p1 != p2) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('كلمتا المرور غير متطابقتين!'),
                              backgroundColor: Color(0xFFD32F2F),
                            ),
                          );
                          return;
                        }
                        setDialogState(() => isProcessing = true);
                        try {
                          await AuthService.instance.completePasswordReset(
                            usernameOrEmail: verifiedUsername,
                            code: codeController.text.trim(),
                            newPassword: p1,
                          );
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('تم التحقق وتحديث كلمة المرور بنجاح! سجّل الدخول الآن.'),
                              backgroundColor: Color(0xFF388E3C),
                            ),
                          );
                        } catch (err) {
                          setDialogState(() => isProcessing = false);
                          final msg = err.toString().replaceFirst('StateError: ', '');
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(msg), backgroundColor: const Color(0xFFD32F2F)),
                          );
                        }
                      }
                    },
              child: isProcessing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                    )
                  : Text(
                      step == 1
                          ? "إرسال رمز التحقق"
                          : (step == 2 ? "تأكيد الرمز" : "حفظ كلمة المرور"),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Theme Colors exactly matching the Figma design screenshots
    final bgColor = _isDarkMode ? const Color(0xFF070C11) : const Color(0xFFF9FAF9);
    final titleColor = _isDarkMode ? Colors.white : const Color(0xFF1F2421);
    final sagePrimary = _isDarkMode ? const Color(0xFF98B59F) : const Color(0xFF75967E);
    final sageOutline = _isDarkMode ? const Color(0xFF394C40) : const Color(0xFF96AC9D);
    final sageIcon = _isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF628069);
    final sageMuted = _isDarkMode ? const Color(0xFF6B8070) : const Color(0xFF6D8574);
    final buttonTextColor = _isDarkMode ? const Color(0xFF131E16) : Colors.white;
    final dividerColor = _isDarkMode ? const Color(0xFF233228) : const Color(0xFFC8D7CC);
    final inputBg = _isDarkMode ? Colors.transparent : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        children: [
          // Elegant Sage Green Ribbon Waves at the Top
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 190,
            child: CustomPaint(
              painter: WaveRibbonPainter(isDarkMode: _isDarkMode),
            ),
          ),

          // Main Scrollable Content
          SafeArea(
            child: Column(
              children: [
                // Top Navigation Bar (Gear Settings & Sign Up Button)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Settings Gear Button
                      InkWell(
                        onTap: _showAppearanceMenu,
                        borderRadius: BorderRadius.circular(22),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: sageOutline.withOpacity(0.55), width: 1.2),
                            color: _isDarkMode ? Colors.black12 : Colors.white54,
                          ),
                          child: Icon(
                            Icons.settings_outlined,
                            color: sageIcon,
                            size: 21,
                          ),
                        ),
                      ),

                      // Sign Up Capsule Pill Button
                      InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => RegisterScreen(initialDarkMode: _isDarkMode)),
                          );
                        },
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: sageOutline.withOpacity(0.65), width: 1.2),
                            color: _isDarkMode ? Colors.black12 : Colors.white54,
                          ),
                          child: Text(
                            "Sign Up",
                            style: TextStyle(
                              color: sageIcon,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Center Scrollable Form Area
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const SizedBox(height: 10),

                          // Main Title: "Sign In"
                          Text(
                            "Sign In",
                            style: TextStyle(
                              fontSize: 42,
                              fontWeight: FontWeight.w800,
                              color: titleColor,
                              letterSpacing: -0.5,
                            ),
                          ),

                          const SizedBox(height: 48),

                          // Field 1: Email / Username
                          Container(
                            height: 54,
                            decoration: BoxDecoration(
                              color: inputBg,
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(color: sageOutline, width: 1.4),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: Row(
                              children: [
                                Icon(Icons.mail_outline_rounded, color: sageIcon, size: 21),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: _identifierController,
                                    keyboardType: TextInputType.emailAddress,
                                    style: TextStyle(color: titleColor, fontSize: 15),
                                    decoration: InputDecoration(
                                      hintText: "example@email.com",
                                      hintStyle: TextStyle(
                                        color: sageMuted,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w400,
                                      ),
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Field 2: Password
                          Container(
                            height: 54,
                            decoration: BoxDecoration(
                              color: inputBg,
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(color: sageOutline, width: 1.4),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: Row(
                              children: [
                                Icon(Icons.lock_rounded, color: sageIcon, size: 20),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: _passwordController,
                                    obscureText: _obscurePassword,
                                    style: TextStyle(color: titleColor, fontSize: 16),
                                    decoration: InputDecoration(
                                      hintText: "••••••••••••",
                                      hintStyle: TextStyle(
                                        color: sageMuted,
                                        fontSize: 18,
                                        letterSpacing: 2,
                                      ),
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                    color: sageIcon.withOpacity(0.7),
                                    size: 19,
                                  ),
                                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 10),

                          // "Forgot password?" Link (Right-aligned under password)
                          Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: InkWell(
                                onTap: _showForgotPasswordDialog,
                                child: Text(
                                  "Forgot password?",
                                  style: TextStyle(
                                    color: _isDarkMode ? const Color(0xFF7E9B85) : const Color(0xFF4F6E56),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 28),

                          // Primary "Sign In" Button
                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: sagePrimary,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                              ),
                              onPressed: _isLoading ? null : _login,
                              child: _isLoading
                                  ? SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: buttonTextColor,
                                      ),
                                    )
                                  : Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.login_rounded, color: buttonTextColor, size: 20),
                                        const SizedBox(width: 8),
                                        Text(
                                          "Sign In",
                                          style: TextStyle(
                                            color: buttonTextColor,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 17,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),

                          const SizedBox(height: 34),

                          // Divider: "or Sign In with"
                          Row(
                            children: [
                              Expanded(child: Divider(color: dividerColor, thickness: 1)),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                child: Text(
                                  "or Sign In with",
                                  style: TextStyle(
                                    color: sageMuted,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ),
                              Expanded(child: Divider(color: dividerColor, thickness: 1)),
                            ],
                          ),

                          const SizedBox(height: 22),

                          // 4 Social Circular Buttons (Google, Instagram, X, TikTok)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _buildSocialCircle(
                                icon: Text(
                                  "G",
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    color: sageIcon,
                                    fontFamily: 'sans-serif',
                                  ),
                                ),
                                sageOutline: sageOutline,
                                isDark: _isDarkMode,
                                onTap: () => _onSocialTap("Google"),
                              ),
                              const SizedBox(width: 16),
                              _buildSocialCircle(
                                icon: Icon(Icons.camera_alt_outlined, color: sageIcon, size: 22),
                                sageOutline: sageOutline,
                                isDark: _isDarkMode,
                                onTap: () => _onSocialTap("Instagram"),
                              ),
                              const SizedBox(width: 16),
                              _buildSocialCircle(
                                icon: Text(
                                  "𝕏",
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: sageIcon,
                                  ),
                                ),
                                sageOutline: sageOutline,
                                isDark: _isDarkMode,
                                onTap: () => _onSocialTap("X"),
                              ),
                              const SizedBox(width: 16),
                              _buildSocialCircle(
                                icon: Icon(Icons.music_note_rounded, color: sageIcon, size: 23),
                                sageOutline: sageOutline,
                                isDark: _isDarkMode,
                                onTap: () => _onSocialTap("TikTok"),
                              ),
                            ],
                          ),

                          const SizedBox(height: 46),

                          // Bottom Footer Caption: "Secure and encrypted login"
                          Text(
                            "Secure and encrypted login",
                            style: TextStyle(
                              color: sageMuted.withOpacity(0.85),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _onSocialTap(String provider) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        backgroundColor: _isDarkMode ? const Color(0xFF141920) : const Color(0xFFE8EFE9),
        content: Text(
          "تسجيل الدخول عبر $provider متاح حالياً عبر اسم المستخدم والرمز المشفر",
          style: TextStyle(
            color: _isDarkMode ? Colors.white : const Color(0xFF1C261F),
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildSocialCircle({
    required Widget icon,
    required Color sageOutline,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? Colors.transparent : Colors.white,
          border: Border.all(color: sageOutline, width: 1.4),
        ),
        child: Center(child: icon),
      ),
    );
  }
}

/// CustomPainter that renders the smooth, elegant ribbon waves at the top
class WaveRibbonPainter extends CustomPainter {
  final bool isDarkMode;
  const WaveRibbonPainter({required this.isDarkMode});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Palette for waves matching the sage-green ribbons in the screenshot
    final primarySage = isDarkMode ? const Color(0xFF8AA890) : const Color(0xFF75967E);

    // Wave 1 - Large soft translucent wave
    final path1 = Path();
    path1.moveTo(0, h * 0.35);
    path1.cubicTo(w * 0.28, h * 0.85, w * 0.65, h * 0.12, w, h * 0.52);
    path1.lineTo(w, 0);
    path1.lineTo(0, 0);
    path1.close();

    final paint1 = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          primarySage.withOpacity(isDarkMode ? 0.24 : 0.30),
          primarySage.withOpacity(isDarkMode ? 0.08 : 0.12),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;
    canvas.drawPath(path1, paint1);

    // Wave 2 - Secondary overlapping ribbon
    final path2 = Path();
    path2.moveTo(0, h * 0.62);
    path2.cubicTo(w * 0.35, h * 0.18, w * 0.72, h * 0.88, w, h * 0.32);
    path2.lineTo(w, 0);
    path2.lineTo(0, 0);
    path2.close();

    final paint2 = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          primarySage.withOpacity(isDarkMode ? 0.18 : 0.24),
          primarySage.withOpacity(isDarkMode ? 0.05 : 0.08),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;
    canvas.drawPath(path2, paint2);

    // Wave stroke lines for the organic ribbon contours
    final strokePaint1 = Paint()
      ..color = primarySage.withOpacity(isDarkMode ? 0.45 : 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final linePath1 = Path();
    linePath1.moveTo(0, h * 0.35);
    linePath1.cubicTo(w * 0.28, h * 0.85, w * 0.65, h * 0.12, w, h * 0.52);
    canvas.drawPath(linePath1, strokePaint1);

    final strokePaint2 = Paint()
      ..color = primarySage.withOpacity(isDarkMode ? 0.35 : 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;

    final linePath2 = Path();
    linePath2.moveTo(0, h * 0.62);
    linePath2.cubicTo(w * 0.35, h * 0.18, w * 0.72, h * 0.88, w, h * 0.32);
    canvas.drawPath(linePath2, strokePaint2);

    final strokePaint3 = Paint()
      ..color = primarySage.withOpacity(isDarkMode ? 0.22 : 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final linePath3 = Path();
    linePath3.moveTo(0, h * 0.48);
    linePath3.cubicTo(w * 0.30, h * 0.52, w * 0.68, h * 0.42, w, h * 0.44);
    canvas.drawPath(linePath3, strokePaint3);
  }

  @override
  bool shouldRepaint(covariant WaveRibbonPainter oldDelegate) =>
      oldDelegate.isDarkMode != isDarkMode;
}
