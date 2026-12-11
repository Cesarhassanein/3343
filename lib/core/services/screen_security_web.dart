// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;

StreamSubscription<html.MouseEvent>? _contextSub;
StreamSubscription<html.MouseEvent>? _dragSub;
StreamSubscription<html.KeyboardEvent>? _keySub;
StreamSubscription<html.Event>? _blurSub;
StreamSubscription<html.Event>? _focusSub;
StreamSubscription<html.Event>? _visSub;

void initWebScreenSecurity({
  required void Function() onCaptureAttempt,
  required void Function(bool obscured) onVisibilityChange,
}) {
  disposeWebScreenSecurity();

  // 1. Prevent right-click "Save image/video as"
  _contextSub = html.document.onContextMenu.listen((event) {
    event.preventDefault();
  });

  // 2. Prevent dragging images/videos out of browser
  _dragSub = html.document.onDragStart.listen((event) {
    final target = event.target;
    if (target is html.ImageElement || target is html.VideoElement || target is html.CanvasElement) {
      event.preventDefault();
    }
  });

  // 3. Intercept PrintScreen, Ctrl+S, Ctrl+P, Ctrl+Shift+S, Cmd+Shift+3/4/5
  _keySub = html.window.onKeyDown.listen((event) {
    final key = (event.key ?? '').toLowerCase();
    final mod = event.ctrlKey || event.metaKey;
    final isPrintScreen = key == 'printscreen' || event.keyCode == 44;
    final isSaveOrPrint = mod && (key == 's' || key == 'p');
    final isShiftSnip = mod && event.shiftKey && (key == 's' || key == '3' || key == '4' || key == '5');
    if (isPrintScreen || isSaveOrPrint || isShiftSnip) {
      event.preventDefault();
      onCaptureAttempt();
    }
  });

  // 4. Blur/obscure sensitive media when window/tab loses focus
  _blurSub = html.window.onBlur.listen((_) => onVisibilityChange(true));
  _focusSub = html.window.onFocus.listen((_) => onVisibilityChange(false));
  _visSub = html.document.onVisibilityChange.listen((_) {
    onVisibilityChange(html.document.hidden == true);
  });
}

void disposeWebScreenSecurity() {
  _contextSub?.cancel();
  _dragSub?.cancel();
  _keySub?.cancel();
  _blurSub?.cancel();
  _focusSub?.cancel();
  _visSub?.cancel();
  _contextSub = null;
  _dragSub = null;
  _keySub = null;
  _blurSub = null;
  _focusSub = null;
  _visSub = null;
}
