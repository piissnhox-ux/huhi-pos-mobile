import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var receiptChannel: FlutterMethodChannel?
  private var deepLinkChannel: FlutterMethodChannel?
  private var pendingDeepLink: String?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    if let url = launchOptions?[.url] as? URL, url.scheme?.lowercased() == "huhipos" {
      self.pendingDeepLink = url.absoluteString
    }

    if let controller = window?.rootViewController as? FlutterViewController {
      let dlChannel = FlutterMethodChannel(name: "com.huhi.bep/deeplink", binaryMessenger: controller.binaryMessenger)
      self.deepLinkChannel = dlChannel
      dlChannel.setMethodCallHandler { [weak self] call, result in
        if call.method == "getPendingDeepLink" {
          let link = self?.pendingDeepLink
          self?.pendingDeepLink = nil
          result(link)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }

      let channel = FlutterMethodChannel(name: "com.huhi.bep/receipt", binaryMessenger: controller.binaryMessenger)
      self.receiptChannel = channel

      channel.setMethodCallHandler { call, result in
        if call.method == "saveAndSharePng",
           let args = call.arguments as? [String: Any],
           let typedData = args["bytes"] as? FlutterStandardTypedData,
           let image = UIImage(data: typedData.data) {
          UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
          let shouldShare = (args["share"] as? Bool) ?? false
          if shouldShare {
            DispatchQueue.main.async {
              let av = UIActivityViewController(activityItems: [image], applicationActivities: nil)
              if let pop = av.popoverPresentationController {
                pop.sourceView = controller.view
                pop.sourceRect = CGRect(x: controller.view.bounds.midX, y: controller.view.bounds.midY, width: 0, height: 0)
                pop.permittedArrowDirections = []
              }
              controller.present(av, animated: true, completion: nil)
            }
          }
          result(true)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }

      NotificationCenter.default.addObserver(
        forName: UIApplication.userDidTakeScreenshotNotification,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        self?.receiptChannel?.invokeMethod("onScreenshot", arguments: nil)
      }
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if url.scheme?.lowercased() == "huhipos" {
      let raw = url.absoluteString
      self.pendingDeepLink = raw
      DispatchQueue.main.async { [weak self] in
        self?.deepLinkChannel?.invokeMethod("onDeepLink", arguments: raw)
      }
      return true
    }
    return super.application(app, open: url, options: options)
  }
}
