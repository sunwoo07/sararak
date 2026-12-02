import AudioToolbox
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var pageSound: SystemSoundID = 0

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PageSound") else { return }
    // 시스템 사운드는 무음 스위치를 따르고 앱의 playback 세션(세션 음악)과 섞인다.
    // just_audio로 내면 playback 세션이라 무음 스위치를 무시한다.
    if pageSound == 0,
      let path = Bundle.main.path(forResource: registrar.lookupKey(forAsset: "assets/sfx/page.wav"), ofType: nil)
    {
      AudioServicesCreateSystemSoundID(URL(fileURLWithPath: path) as CFURL, &pageSound)
    }
    FlutterMethodChannel(name: "app.sararak.sararak/page_sound", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { [weak self] call, result in
        guard call.method == "play" else { return result(FlutterMethodNotImplemented) }
        if let id = self?.pageSound, id != 0 { AudioServicesPlaySystemSound(id) }
        result(nil)
      }
  }
}
