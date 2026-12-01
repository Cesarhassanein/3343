import 'web_platform_helper_stub.dart'
    if (dart.library.html) 'web_platform_helper_web.dart';

void triggerWebBrowserNotification(String sender, String text) {
  triggerWebNotificationImpl(sender, text);
}

void downloadVCardFileWeb(String vcardContent, String fileName) {
  downloadVCardWebImpl(vcardContent, fileName);
}
