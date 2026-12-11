import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var securityChannel: FlutterMethodChannel?
  private var blurOverlayView: UIVisualEffectView?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleScreenshotDetected),
      name: UIApplication.userDidTakeScreenshotNotification,
      object: nil
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleScreenCaptureChanged),
      name: UIScreen.capturedDidChangeNotification,
      object: nil
    )
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  @objc private func handleScreenshotDetected() {
    DispatchQueue.main.async {
      self.securityChannel?.invokeMethod("onScreenshotDetected", arguments: nil)
    }
  }

  @objc private func handleScreenCaptureChanged() {
    let captured = UIScreen.main.isCaptured
    DispatchQueue.main.async {
      self.securityChannel?.invokeMethod("onScreenRecordingChanged", arguments: captured)
      if captured {
        self.showPrivacyBlur()
      } else {
        self.hidePrivacyBlur()
      }
    }
  }

  private func showPrivacyBlur() {
    guard blurOverlayView == nil, let win = window else { return }
    let blur = UIVisualEffectView(effect: UIBlurEffect(style: .dark))
    blur.frame = win.bounds
    blur.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    win.addSubview(blur)
    blurOverlayView = blur
  }

  private func hidePrivacyBlur() {
    blurOverlayView?.removeFromSuperview()
    blurOverlayView = nil
  }

  override func applicationWillResignActive(_ application: UIApplication) {
    showPrivacyBlur()
    super.applicationWillResignActive(application)
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    if !UIScreen.main.isCaptured {
      hidePrivacyBlur()
    }
    super.applicationDidBecomeActive(application)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "WadiqSecurityPlugin")
    if let messenger = registrar?.messenger() {
      let channel = FlutterMethodChannel(name: "com.wadiq.app/security", binaryMessenger: messenger)
      channel.setMethodCallHandler { call, result in
        switch call.method {
        case "enableSecureScreen":
          result(true)
        case "disableSecureScreen":
          result(true)
        case "isScreenCaptured":
          result(UIScreen.main.isCaptured)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
      self.securityChannel = channel
    }
  }
}
