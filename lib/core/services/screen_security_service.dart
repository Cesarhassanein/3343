import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'auth_service.dart';
import 'chat_service.dart';
import 'wadiq_api_service.dart';
import 'screen_security_web_stub.dart'
    if (dart.library.html) 'screen_security_web.dart';

class ScreenSecurityService extends ChangeNotifier with WidgetsBindingObserver {
  ScreenSecurityService._();
  static final ScreenSecurityService instance = ScreenSecurityService._();

  static const MethodChannel _channel = MethodChannel('com.wadiq.app/security');

  bool _initialized = false;
  bool _isProtectionEnabled = false;
  int _mediaProtectionCount = 0;
  bool _isScreenCaptured = false;
  bool _isAppObscured = false;
  bool _isScreenshotAlertActive = false;
  int _captureAttemptCount = 0;
  Timer? _alertResetTimer;

  bool get isProtectionEnabled => _isProtectionEnabled;
  bool get isScreenCaptured => _isScreenCaptured;
  bool get isAppObscured => _isAppObscured;
  bool get isScreenshotAlertActive => _isScreenshotAlertActive;
  int get captureAttemptCount => _captureAttemptCount;

  bool get shouldHideContent =>
      _isProtectionEnabled && (_isScreenCaptured || _isAppObscured || _isScreenshotAlertActive);

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    WidgetsBinding.instance.addObserver(this);

    if (kIsWeb) {
      initWebScreenSecurity(
        onCaptureAttempt: _handleScreenshotDetected,
        onVisibilityChange: (obscured) {
          if (_isAppObscured != obscured) {
            _isAppObscured = obscured;
            notifyListeners();
          }
        },
      );
    } else {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onScreenshotDetected') {
          _handleScreenshotDetected();
        } else if (call.method == 'onScreenRecordingChanged') {
          final captured = call.arguments == true;
          _handleRecordingChanged(captured);
        }
      });
      await setSecureFlag(false);
      await checkRecordingStatus();
    }
  }

  void acquireMediaProtection() {
    _mediaProtectionCount++;
    if (_mediaProtectionCount == 1) {
      setSecureFlag(true);
    }
  }

  void releaseMediaProtection() {
    if (_mediaProtectionCount > 0) {
      _mediaProtectionCount--;
    }
    if (_mediaProtectionCount == 0) {
      setSecureFlag(false);
    }
  }

  Future<void> setSecureFlag(bool enable) async {
    _isProtectionEnabled = enable;
    if (!kIsWeb) {
      try {
        await _channel.invokeMethod(enable ? 'enableSecureScreen' : 'disableSecureScreen');
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<bool> checkRecordingStatus() async {
    if (kIsWeb) return false;
    try {
      final res = await _channel.invokeMethod<bool>('isScreenCaptured');
      final captured = res == true;
      if (_isScreenCaptured != captured) {
        _isScreenCaptured = captured;
        notifyListeners();
      }
      return captured;
    } catch (_) {
      return false;
    }
  }

  void _handleScreenshotDetected() {
    _captureAttemptCount++;
    _isScreenshotAlertActive = true;
    notifyListeners();

    _alertResetTimer?.cancel();
    _alertResetTimer = Timer(const Duration(seconds: 3), () {
      _isScreenshotAlertActive = false;
      notifyListeners();
    });

    _logSecurityEvent('محاولة التقاط شاشة (Screenshot)');
  }

  void _handleRecordingChanged(bool captured) {
    if (_isScreenCaptured != captured) {
      _isScreenCaptured = captured;
      notifyListeners();
      if (captured) {
        _logSecurityEvent('اكتشاف تسجيل شاشة أو بث خارجي');
      }
    }
  }

  void _logSecurityEvent(String summary) {
    try {
      final actor = AuthService.instance.currentUser.username;
      WadiqApiService.instance.logTelegramEvent(
        channelKey: TelegramStorageChannels.auditLogs,
        summary: '🛡️ تنبيه حماية الشاشة: $summary',
        actor: actor,
        payload: {
          'event': summary,
          'attempts': _captureAttemptCount,
          'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        },
      );
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (kIsWeb) return;
    final obscured = state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden;
    if (_isAppObscured != obscured) {
      _isAppObscured = obscured;
      notifyListeners();
    }
    if (state == AppLifecycleState.resumed) {
      setSecureFlag(_mediaProtectionCount > 0);
      checkRecordingStatus();
    }
  }

  @override
  void dispose() {
    _alertResetTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (kIsWeb) disposeWebScreenSecurity();
    super.dispose();
  }
}
