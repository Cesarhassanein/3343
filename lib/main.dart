import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/theme/wadiq_theme.dart';
import 'core/services/supabase_config.dart';
import 'core/services/auth_service.dart';
import 'core/services/wadiq_api_service.dart';
import 'core/services/chat_settings_service.dart';
import 'core/services/reels_settings_service.dart';
import 'core/services/screen_security_service.dart';
import 'core/services/feature_flag_service.dart';
import 'core/services/deep_link_service.dart';
import 'core/utils/picker_initializer.dart';
import 'features/shell/presentation/screens/main_shell_screen.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'features/more/presentation/screens/all_screens_catalog_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setupImagePicker();
  await WadiqApiService.instance.init();
  await SupabaseConfig.initialize();
  await AuthService.instance.initSession();
  await ChatSettingsService.instance.init();
  await ReelsSettingsService.instance.init();
  await ScreenSecurityService.instance.init();
  FeatureFlagService.instance.refresh();
  DeepLinkService.instance.init();
  runApp(const WadiqApp());
}

class WadiqApp extends StatelessWidget {
  const WadiqApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: DeepLinkService.navigatorKey,
      title: 'ودق - Wadiq',
      debugShowCheckedModeBanner: false,
      theme: WadiqTheme.darkTheme,
      locale: const Locale('ar'),
      supportedLocales: const [
        Locale('ar'),
        Locale('en'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        return ListenableBuilder(
          listenable: ScreenSecurityService.instance,
          builder: (context, _) {
            final sec = ScreenSecurityService.instance;
            final showAlert = sec.isScreenshotAlertActive || sec.isScreenCaptured;
            return Stack(
              children: [
                if (child != null) child,
                if (showAlert)
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 8,
                    left: 16,
                    right: 16,
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF132230).withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFF6BA683), width: 1.3),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.shield_rounded, color: Color(0xFF6BA683), size: 18),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                sec.isScreenCaptured
                                    ? 'تم اكتشاف تسجيل شاشة — المحتوى محمي ومخفي تلقائياً'
                                    : 'تم رصد محاولة لقطة شاشة — محتوى ودق محمي',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
      home: Builder(
        builder: (context) {
          final uri = Uri.base;
          final screenId = uri.queryParameters['screen'];
          if (screenId != null && screenId.isNotEmpty) {
            final customScreen = AllScreensCatalogScreen.getScreenById(screenId);
            if (customScreen != null) {
              return customScreen;
            }
          }
          return ValueListenableBuilder<int>(
            valueListenable: AuthService.instance.authVersion,
            builder: (context, _, __) => StreamBuilder(
              stream: SupabaseConfig.client?.auth.onAuthStateChange,
              builder: (context, _) => AuthService.instance.isAuthenticated
                  ? const MainShellScreen()
                  : const LoginScreen(),
            ),
          );
        },
      ),
    );
  }
}
