import 'package:flutter/material.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/post_service.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import '../../../feed/presentation/screens/post_detail_screen.dart';
import '../../../profile/presentation/screens/user_profile_screen.dart';

class NotificationsScreen extends StatefulWidget {
  final bool? initialDarkMode;

  const NotificationsScreen({
    super.key,
    this.initialDarkMode,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late bool _isDarkMode;
  int _selectedFilterIndex = 0;

  final List<String> _filters = [
    "الكل",
    "المتابعات",
    "التعليقات",
    "الإعجابات",
    "المنشورات المتابعة",
  ];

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

  void _markAllAsRead() {
    setState(() {
      NotificationService.instance.markAllAsRead();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("تم تحديد جميع الإشعارات كمقروءة ✓", style: TextStyle(fontFamily: 'Cairo')),
        duration: Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDarkMode;
    final bgColor = isDark ? const Color(0xFF081016) : Colors.white;
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF1C2A20);
    final sageColor = const Color(0xFF759D80);
    final subtextColor = isDark ? const Color(0xFF7E96A6) : const Color(0xFF566C5E);
    final pillBorderColor = isDark ? const Color(0xFF223540) : const Color(0xFFCFDCD3);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Top Bar: Title on Right, Double checkmarks in circle on Left strictly per mockup
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                textDirection: TextDirection.rtl,
                children: [
                  // Title on Right
                  Expanded(
                    child: Text(
                      "الإشعارات والتنبيهات",
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: primaryTextColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),

                  // Circle button with double checkmark on Left
                  GestureDetector(
                    onTap: _markAllAsRead,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: sageColor,
                          width: 1.4,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          Icons.done_all_rounded,
                          color: sageColor,
                          size: 17,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // 2. Filter Capsules Row (starts from Left with "الكل" per mockup)
            SizedBox(
              height: 36,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: _filters.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final isSelected = _selectedFilterIndex == index;
                    return GestureDetector(
                      onTap: () {
                        setState(() => _selectedFilterIndex = index);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSelected ? sageColor : Colors.transparent,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isSelected ? sageColor : pillBorderColor,
                            width: 1.2,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            _filters[index],
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : (isDark ? const Color(0xFFC5D2DB) : const Color(0xFF4A6253)),
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // 3. Center Empty State: Bell icon, Title, Subtitle strictly per mockup
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Bell outline icon
                      Icon(
                        Icons.notifications_none_rounded,
                        color: sageColor,
                        size: 52,
                      ),
                      const SizedBox(height: 16),

                      // Main Title
                      Text(
                        "لا توجد إشعارات في هذا القسم",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: primaryTextColor,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Subtitle
                      Text(
                        "ستظهر هنا أي تفاعلات جديدة فور حدوثها.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: subtextColor,
                          fontSize: 13,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
