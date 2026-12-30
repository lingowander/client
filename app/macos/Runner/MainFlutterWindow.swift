import AVFoundation
import Cocoa
import FlutterMacOS

/// Cafe window. The nib is 800×600; this covers the display and enters
/// macOS fullscreen so the opening is landscape and immersive.
class MainFlutterWindow: NSWindow {
  private let cafeMac = CafeMacBridge()

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    contentViewController = flutterViewController

    RegisterGeneratedPlugins(registry: flutterViewController)
    cafeMac.attach(controller: flutterViewController, window: self)

    super.awakeFromNib()
  }
}

/// Landscape fullscreen and the local advance blip.
/// AVAudioPlayer plays a wav buffer. This object does not record.
final class CafeMacBridge: NSObject, AVAudioPlayerDelegate {
  private var player: AVAudioPlayer?
  private var fullscreenRequested = false
  private weak var window: NSWindow?

  func attach(controller: FlutterViewController, window: NSWindow) {
    self.window = window
    let registrar = controller.registrar(forPlugin: "CafeMac")
    registerAudio(messenger: registrar.messenger)
    registerWindow(messenger: registrar.messenger)
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(onBecomeKey(_:)),
      name: NSWindow.didBecomeKeyNotification,
      object: window
    )
    enterLandscapeFullscreen()
    DispatchQueue.main.async { [weak self] in
      guard let bridge = self else { return }
      bridge.enterLandscapeFullscreen()
    }
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
  }

  /// One entry. A second call must not toggle fullscreen off.
  func enterLandscapeFullscreen() {
    guard let host = window else { return }
    if fullscreenRequested || host.styleMask.contains(.fullScreen) {
      fullscreenRequested = true
      return
    }
    if let screen = host.screen ?? NSScreen.main {
      // Display frames on a Mac are landscape. Matching the screen replaces
      // the 800×600 nib before the fullscreen transition.
      host.setFrame(screen.frame, display: true)
    }
    if !host.isVisible {
      return
    }
    fullscreenRequested = true
    host.collectionBehavior = host.collectionBehavior.union(.fullScreenPrimary)
    DispatchQueue.main.async { [weak host] in
      guard let host = host else { return }
      if host.styleMask.contains(.fullScreen) {
        return
      }
      host.toggleFullScreen(nil)
    }
  }

  @objc private func onBecomeKey(_ notification: Notification) {
    guard notification.object is NSWindow else { return }
    enterLandscapeFullscreen()
  }

  private func registerWindow(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.lingowander/cafe_window",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "enterLandscapeFullscreen" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let bridge = self else {
        result(FlutterError(code: "window", message: "窗口已释放", details: nil))
        return
      }
      bridge.enterLandscapeFullscreen()
      result(nil)
    }
  }

  private func registerAudio(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.lingowander/cafe_audio",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "playWav" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let bridge = self else {
        result(FlutterError(code: "play", message: "播放器已释放", details: nil))
        return
      }
      guard let data = CafeMacBridge.wavData(from: call.arguments), !data.isEmpty else {
        result(FlutterError(code: "empty", message: "没有音频数据", details: nil))
        return
      }
      do {
        try bridge.play(data)
        result(nil)
      } catch {
        result(
          FlutterError(
            code: "play",
            message: error.localizedDescription,
            details: nil
          )
        )
      }
    }
  }

  private func play(_ data: Data) throws {
    let next = try AVAudioPlayer(data: data)
    next.delegate = self
    next.volume = 1
    next.prepareToPlay()
    let previous = player
    player = next
    if !next.play() {
      player = previous
      throw CafeAudioFailure.didNotStart
    }
    previous?.stop()
  }

  func audioPlayerDidFinishPlaying(
    _ finished: AVAudioPlayer,
    successfully _: Bool
  ) {
    if let current = player, current === finished {
      player = nil
    }
  }

  private static func wavData(from arguments: Any?) -> Data? {
    if let typed = arguments as? FlutterStandardTypedData {
      return typed.data
    }
    if let data = arguments as? Data {
      return data
    }
    return nil
  }
}

private enum CafeAudioFailure: LocalizedError {
  case didNotStart

  var errorDescription: String? {
    switch self {
    case .didNotStart:
      return "AVAudioPlayer 未能开始播放"
    }
  }
}
