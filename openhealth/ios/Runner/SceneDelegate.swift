import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  private let privacyCover = AppSnapshotCover()

  override init() {
    super.init()
    // Observe UIKit without intercepting Flutter's scene lifecycle callbacks.
    NotificationCenter.default.addObserver(
      self, selector: #selector(sceneInactive(_:)),
      name: UIScene.willDeactivateNotification, object: nil
    )
    NotificationCenter.default.addObserver(
      self, selector: #selector(sceneActive(_:)),
      name: UIScene.didActivateNotification, object: nil
    )
  }

  @objc private func sceneInactive(_ notification: Notification) {
    guard let scene = notification.object as? UIWindowScene,
          let window, window.windowScene === scene else { return }
    privacyCover.show(in: window)
  }

  @objc private func sceneActive(_ notification: Notification) {
    guard let scene = notification.object as? UIWindowScene,
          window?.windowScene === scene else { return }
    privacyCover.hide()
  }
}

/// No sensor, chart or form content should appear in the switcher thumbnail.
@MainActor
final class AppSnapshotCover {
  private let cover = UIView()

  func show(in window: UIWindow) {
    cover.frame = window.bounds
    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    cover.backgroundColor = .systemBackground
    cover.isOpaque = true
    cover.accessibilityElementsHidden = true
    window.addSubview(cover)
  }

  func hide() {
    cover.removeFromSuperview()
  }
}
