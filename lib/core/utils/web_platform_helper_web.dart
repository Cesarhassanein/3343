import 'dart:convert';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

void triggerWebNotificationImpl(String sender, String text) {
  try {
    if (html.Notification.permission == 'granted') {
      html.Notification(
        "رسالة جديدة من @$sender",
        body: text.isNotEmpty ? text : "أرسل لك ملفاً أو وسائط",
        icon: "/favicon.png",
      );
    } else if (html.Notification.permission != 'denied') {
      html.Notification.requestPermission().then((permission) {
        if (permission == 'granted') {
          html.Notification(
            "رسالة جديدة من @$sender",
            body: text.isNotEmpty ? text : "أرسل لك ملفاً أو وسائط",
            icon: "/favicon.png",
          );
        }
      });
    }
  } catch (_) {}
}

void downloadVCardWebImpl(String vcardContent, String fileName) {
  try {
    final bytes = utf8.encode(vcardContent);
    final blob = html.Blob([bytes], 'text/vcard');
    final url = html.Url.createObjectUrlFromBlob(blob);
    html.AnchorElement(href: url)
      ..setAttribute("download", fileName)
      ..click();
    html.Url.revokeObjectUrl(url);
  } catch (_) {}
}
