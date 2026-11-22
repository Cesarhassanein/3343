import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/auth_service.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import 'chat_appearance_settings_screen.dart';
import 'chat_folders_settings_screen.dart';
import 'reels_main_settings_screen.dart';

class SettingsScreen extends StatefulWidget {
  final bool? initialDarkMode;
  const SettingsScreen({super.key, this.initialDarkMode});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _isDarkMode;
  bool _retentionAlerts = true;
  bool _soundEnabled = true;
  bool _mediaAutoDownload = true;

  @override
  void initState() {
    super.initState();
    final uri = Uri.base;
    if (uri.queryParameters.containsKey('theme')) {
      _isDarkMode = uri.queryParameters['theme'] != 'light';
    } else {
      _isDarkMode = widget.initialDarkMode ?? AuthSessionTheme.isDarkMode;
    }
  }

  void _showEditProfileDialog() {
    final user = AuthService.instance.currentUser;
    final nameController = TextEditingController(text: user.fullName.isNotEmpty ? user.fullName : "طالب جامعي");
    final bioController = TextEditingController(text: user.bio ?? '');

    final isDark = _isDarkMode;
    final menuBg = isDark ? const Color(0xFF0D171E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1C2A20);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: menuBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.grey),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                  Text("تعديل الملف الشخصي",
                      style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 18, fontFamily: 'Cairo')),
                ],
              ),
              const SizedBox(height: 16),
              Text("الاسم الكامل الأكاديمي:",
                  textAlign: TextAlign.right, style: TextStyle(color: textColor, fontSize: 13, fontFamily: 'Cairo')),
              const SizedBox(height: 6),
              TextField(
                controller: nameController,
                textAlign: TextAlign.right,
                style: TextStyle(color: textColor, fontFamily: 'Cairo'),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: isDark ? const Color(0xFF13222B) : const Color(0xFFF0F5F2),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 14),
              Text("نبذة / التخصص:",
                  textAlign: TextAlign.right, style: TextStyle(color: textColor, fontSize: 13, fontFamily: 'Cairo')),
              const SizedBox(height: 6),
              TextField(
                controller: bioController,
                textAlign: TextAlign.right,
                maxLines: 2,
                style: TextStyle(color: textColor, fontFamily: 'Cairo'),
                decoration: InputDecoration(
                  hintText: "مثال: طالب علوم الحاسوب • جامعة بغداد",
                  hintStyle: const TextStyle(color: Colors.grey),
                  filled: true,
                  fillColor: isDark ? const Color(0xFF13222B) : const Color(0xFFF0F5F2),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF759D80),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                  child: const Text("حفظ التغييرات", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, fontFamily: 'Cairo')),
                  onPressed: () async {
                    final newName = nameController.text.trim();
                    final newBio = bioController.text.trim();
                    if (newName.isNotEmpty) {
                      await AuthService.instance.updateProfile(fullName: newName, bio: newBio);
                      if (mounted) setState(() {});
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text("تم تحديث الملف الشخصي بنجاح!", style: TextStyle(fontFamily: 'Cairo')),
                          duration: Duration(seconds: 1),
                        ),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _confirmLogout() {
    final isDark = _isDarkMode;
    final menuBg = isDark ? const Color(0xFF0D171E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1C2A20);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: menuBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text("تسجيل الخروج", textAlign: TextAlign.right, style: TextStyle(color: textColor, fontFamily: 'Cairo')),
        content: Text(
          "هل أنت متأكد من رغبتك في تسجيل الخروج من حسابك؟",
          textAlign: TextAlign.right,
          style: TextStyle(color: textColor, fontFamily: 'Cairo'),
        ),
        actions: [
          TextButton(
            child: const Text("إلغاء", style: TextStyle(color: Colors.grey, fontFamily: 'Cairo')),
            onPressed: () => Navigator.pop(ctx),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text("خروج", style: TextStyle(fontFamily: 'Cairo')),
            onPressed: () async {
              Navigator.pop(ctx);
              await AuthService.instance.logout();
              if (!mounted) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final isDark = _isDarkMode;
    final bgColor = isDark ? const Color(0xFF081016) : Colors.white;
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF1C2A20);
    final cardBorder = isDark ? const Color(0xFF1E313D) : const Color(0xFFCFDCD3);
    final sageColor = const Color(0xFF759D80);
    final subtextColor = isDark ? const Color(0xFF7E96A6) : const Color(0xFF566C5E);
    final dividerColor = isDark ? const Color(0xFF16252C) : const Color(0xFFE5EDE7);

    final displayName = user.fullName.isNotEmpty ? user.fullName : "طالب جامعي";
    final username = user.username.isNotEmpty ? user.username : "wadiq_user";
    final role = user.role.isNotEmpty ? user.role : "طالب";

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Top Bar: Title strictly on Right per mockup
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                textDirection: TextDirection.rtl,
                children: [
                  Expanded(
                    child: Text(
                      "الإعدادات والخصوصية",
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: primaryTextColor,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2. Main Scrollable Settings Content
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                children: [
                  // User Info Card
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cardBorder, width: 1.2),
                    ),
                    child: Row(
                      textDirection: TextDirection.rtl,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // User texts on Right
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              displayName,
                              style: TextStyle(
                                color: primaryTextColor,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "@$username • $role",
                              style: TextStyle(
                                color: subtextColor,
                                fontSize: 12.5,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),

                        // Edit Pencil Icon on Left
                        GestureDetector(
                          onTap: _showEditProfileDialog,
                          child: Icon(
                            Icons.mode_edit_outline_rounded,
                            color: sageColor,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Section: سياسة بقاء المحتوى والتجديد (10 أيام)
                  _buildSectionHeader("سياسة بقاء المحتوى والتجديد (10 أيام)", subtextColor),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cardBorder, width: 1.2),
                    ),
                    child: Column(
                      children: [
                        // Top row: Hourglass + Description
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            textDirection: TextDirection.rtl,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.hourglass_top_rounded,
                                color: sageColor,
                                size: 22,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      "قاعدة الـ 10 أيام للمنشورات",
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        color: primaryTextColor,
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      "يختفي كل منشور تلقائياً بعد مرور 10 أيام، ويمكن تجديده لمدة 10 أيام إضافية فقط خلال آخر 24 ساعة من صلاحيته.",
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        color: primaryTextColor,
                                        fontSize: 12,
                                        height: 1.45,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        Divider(color: dividerColor, height: 1),

                        // Bottom row: Switch
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          child: Row(
                            textDirection: TextDirection.rtl,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // Text on Right
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      "تنبيهات اقتراب الحذف",
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        color: primaryTextColor,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      "إشعارك قبل 24 ساعة لتجديد منشوراتك قبل أرشفاتها",
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        color: subtextColor,
                                        fontSize: 11.5,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Switch on Left
                              _buildCustomSwitch(
                                value: _retentionAlerts,
                                activeColor: sageColor,
                                isDark: isDark,
                                onChanged: (val) => setState(() => _retentionAlerts = val),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Section: قسم المراسلات
                  _buildSectionHeader("قسم المراسلات", subtextColor),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cardBorder, width: 1.2),
                    ),
                    child: Column(
                      children: [
                        // Row 1: 1_ المحادثات
                        InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const ChatAppearanceSettingsScreen()),
                            );
                          },
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            child: Row(
                              textDirection: TextDirection.rtl,
                              children: [
                                Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  color: sageColor,
                                  size: 22,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        "1_ المحادثات",
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          color: primaryTextColor,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'Cairo',
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        "حجم الخط، الخلفيات، الألوان، زاوية الرسالة، عرض القائمة",
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          color: primaryTextColor,
                                          fontSize: 11.5,
                                          fontFamily: 'Cairo',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Transform.flip(
                                  flipX: true,
                                  child: Icon(
                                    Icons.chevron_left_rounded,
                                    color: primaryTextColor,
                                    size: 22,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        Divider(color: dividerColor, height: 1),

                        // Row 2: 2_ مجلدات المحادثات
                        InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const ChatFoldersSettingsScreen()),
                            );
                          },
                          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            child: Row(
                              textDirection: TextDirection.rtl,
                              children: [
                                Icon(
                                  Icons.folder_rounded,
                                  color: sageColor,
                                  size: 22,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        "2_ مجلدات المحادثات",
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          color: primaryTextColor,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'Cairo',
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        "إنشاء مجلدات مخصصة، تغيير الترتيب، تصنيف المحادثات",
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          color: primaryTextColor,
                                          fontSize: 11.5,
                                          fontFamily: 'Cairo',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Transform.flip(
                                  flipX: true,
                                  child: Icon(
                                    Icons.chevron_left_rounded,
                                    color: primaryTextColor,
                                    size: 22,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Section: 2_ قسم الريلز
                  _buildSectionHeader("2_ قسم الريلز", subtextColor),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cardBorder, width: 1.2),
                    ),
                    child: InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const ReelsMainSettingsScreen()),
                        );
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(
                          textDirection: TextDirection.rtl,
                          children: [
                            Icon(
                              Icons.smart_display_outlined,
                              color: sageColor,
                              size: 22,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    "إعدادات الريلز الشاملة",
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      color: primaryTextColor,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    "التفاعلات، أذونات الظهور، تفضيلات المحتوى،\nالمحذوف مؤخراً ومركز الأنشطة",
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      color: primaryTextColor,
                                      fontSize: 11.5,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Transform.flip(
                              flipX: true,
                              child: Icon(
                                Icons.chevron_left_rounded,
                                color: primaryTextColor,
                                size: 22,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Section: الإشعارات والتواصل
                  _buildSectionHeader("الإشعارات والتواصل", subtextColor),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cardBorder, width: 1.2),
                    ),
                    child: Column(
                      children: [
                        // Row 1: أصوات الإشعارات والتنبيهات
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          child: Row(
                            textDirection: TextDirection.rtl,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      "أصوات الإشعارات والتنبيهات",
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        color: primaryTextColor,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      "نغمات مميزة للرسائل والقنوات الأكاديمية",
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        color: subtextColor,
                                        fontSize: 11.5,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _buildCustomSwitch(
                                value: _soundEnabled,
                                activeColor: sageColor,
                                isDark: isDark,
                                onChanged: (val) => setState(() => _soundEnabled = val),
                              ),
                            ],
                          ),
                        ),

                        Divider(color: dividerColor, height: 1),

                        // Row 2: التحميل التلقائي للوسائط
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          child: Row(
                            textDirection: TextDirection.rtl,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      "التحميل التلقائي للوسائط",
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        color: primaryTextColor,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      "تنزيل الملازم والصور عبر الشبكة",
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        color: subtextColor,
                                        fontSize: 11.5,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _buildCustomSwitch(
                                value: _mediaAutoDownload,
                                activeColor: sageColor,
                                isDark: isDark,
                                onChanged: (val) => setState(() => _mediaAutoDownload = val),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Section: المظهر (تبديل الوضع الليلي والنهاري)
                  _buildSectionHeader("المظهر والعرض", subtextColor),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cardBorder, width: 1.2),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        textDirection: TextDirection.rtl,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  _isDarkMode ? "الوضع الليلي 🌙" : "الوضع النهاري ☀️",
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    color: primaryTextColor,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _isDarkMode ? "تفعيل المظهر الداكن الهادئ للعين" : "تفعيل المظهر النهاري المشرق",
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    color: subtextColor,
                                    fontSize: 11.5,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _buildCustomSwitch(
                            value: _isDarkMode,
                            activeColor: sageColor,
                            isDark: isDark,
                            onChanged: (val) {
                              setState(() {
                                _isDarkMode = val;
                                AuthSessionTheme.isDarkMode = val;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Logout Button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.redAccent, width: 1.2),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                      onPressed: _confirmLogout,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.logout_rounded, color: Colors.redAccent, size: 20),
                          SizedBox(width: 8),
                          Text(
                            "تسجيل الخروج",
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.only(right: 6, bottom: 6),
      child: Text(
        title,
        textAlign: TextAlign.right,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          fontFamily: 'Cairo',
        ),
      ),
    );
  }

  Widget _buildCustomSwitch({
    required bool value,
    required Color activeColor,
    required bool isDark,
    required ValueChanged<bool> onChanged,
  }) {
    return Transform.scale(
      scale: 0.82,
      child: Switch(
        value: value,
        activeColor: Colors.white,
        activeTrackColor: activeColor,
        inactiveTrackColor: isDark ? const Color(0xFF1E313D) : const Color(0xFFCFDCD3),
        inactiveThumbColor: Colors.white,
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
        onChanged: onChanged,
      ),
    );
  }
}
