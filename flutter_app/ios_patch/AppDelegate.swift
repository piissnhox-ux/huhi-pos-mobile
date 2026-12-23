import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var receiptChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(name: "com.huhi.bep/receipt", binaryMessenger: controller.binaryMessenger)
      self.receiptChannel = channel

      channel.setMethodCallHandler { call, result in
        if call.method == "saveAndSharePng",
           let args = call.arguments as? [String: Any],
           let typedData = args["bytes"] as? FlutterStandardTypedData,
           let image = UIImage(data: typedData.data) {
          UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
          DispatchQueue.main.async {
            let av = UIActivityViewController(activityItems: [image], applicationActivities: nil)
            if let pop = av.popoverPresentationController {
              pop.sourceView = controller.view
              pop.sourceRect = CGRect(x: controller.view.bounds.midX, y: controller.view.bounds.midY, width: 0, height: 0)
              pop.permittedArrowDirections = []
            }
            controller.present(av, animated: true, completion: nil)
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
      return true
    }
    return super.application(app, open: url, options: options)
  }
}
