import AVFoundation
import ImageIO
import Vision

#if os(iOS)
  import Flutter
  import PhotosUI
  import UIKit
  import UniformTypeIdentifiers
#else
  import Cocoa
  import FlutterMacOS
#endif

/// Local package-label reader shared by the iOS and macOS apps.
/// Frames are analyzed in memory, never saved, logged or sent anywhere.
/// One attempt owns the camera or the system picker. Leaving the app ends it.
final class SensorQRChannel {
  private let channel: FlutterMethodChannel
  private var attempt: SensorQRAttempt?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "com.openglucose.app/sensor_qr", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, reply in
      guard let self = self else { return reply(FlutterMethodNotImplemented) }
      switch call.method {
      case "isAvailable":
        reply(AVCaptureDevice.default(for: .video) != nil)
      case "canPickPhoto":
        #if os(iOS)
          reply(true)
        #else
          reply(false)
        #endif
      case "cancel":
        self.attempt?.finish(nil)
        reply(nil)
      case "scan":
        guard let text = SensorQRText(call.arguments) else {
          return reply(FlutterError(code: "failed", message: nil, details: nil))
        }
        self.start(reply)?.beginCamera(text)
      case "pickPhoto":
        #if os(iOS)
          self.start(reply)?.beginPhoto()
        #else
          reply(FlutterError(code: "unavailable", message: nil, details: nil))
        #endif
      default:
        reply(FlutterMethodNotImplemented)
      }
    }
  }

  private func start(_ reply: @escaping FlutterResult) -> SensorQRAttempt? {
    guard attempt == nil else {
      reply(FlutterError(code: "failed", message: nil, details: nil))
      return nil
    }
    let next = SensorQRAttempt { [weak self] result in
      self?.attempt = nil
      switch result {
      case .success(let value): reply(value)
      case .failure(let error):
        reply(FlutterError(code: error.rawValue, message: nil, details: nil))
      }
    }
    attempt = next
    return next
  }
}

/// The app language can differ from the system language, so Dart supplies text.
struct SensorQRText {
  let title: String
  let hint: String
  let cancel: String

  init?(_ arguments: Any?) {
    guard let values = arguments as? [String: Any],
      let title = values["title"] as? String,
      let hint = values["hint"] as? String,
      let cancel = values["cancel"] as? String
    else { return nil }
    self.title = title
    self.hint = hint
    self.cancel = cancel
  }
}

enum SensorQRFailure: String, Error {
  case denied, unavailable, failed, unreadable
}

enum SensorQRCodes {
  static let symbologies: [VNBarcodeSymbology] = [.QR, .dataMatrix]

  /// Two different codes in view are ambiguous. Never pick one for the user.
  static func single(_ payloads: [String?]) -> String? {
    let values = Set(payloads)
    guard values.count == 1, let value = values.first ?? nil,
      !value.trimmingCharacters(in: .whitespaces).isEmpty, value.count <= 4096
    else { return nil }
    return value
  }

  static func decode(_ handler: VNImageRequestHandler) throws -> String? {
    let request = VNDetectBarcodesRequest()
    request.symbologies = symbologies
    try handler.perform([request])
    let codes = request.results ?? []
    return single(codes.map { $0.payloadStringValue })
  }

  /// Read one still image in the provider's callback, before the system
  /// deletes its temporary file. Avoid loading a full-resolution bitmap.
  static func photo(at url: URL) -> CGImage? {
    guard url.isFileURL,
      let file = try? FileManager.default.attributesOfItem(atPath: url.path),
      file[.type] as? FileAttributeType == .typeRegular,
      let size = file[.size] as? Int, (1...32 * 1024 * 1024).contains(size),
      let source = CGImageSourceCreateWithURL(
        url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
      CGImageSourceGetStatus(source) == .statusComplete, CGImageSourceGetCount(source) == 1,
      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let width = properties[kCGImagePropertyPixelWidth] as? Int,
      let height = properties[kCGImagePropertyPixelHeight] as? Int,
      (1...16384).contains(width), (1...16384).contains(height), width * height <= 64_000_000
    else { return nil }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: 2048,
      kCGImageSourceShouldCacheImmediately: true,
    ]
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
  }
}

/// Keep attempt state on main. Camera capture and image decoding run off main.
private final class SensorQRAttempt: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
  private let completion: (Result<String?, SensorQRFailure>) -> Void
  private var session: AVCaptureSession?
  private var photoLoad: Progress?
  private let queue = DispatchQueue(label: "com.openglucose.app.sensor-qr")
  private var finished = false
  private var timeout: Timer?
  private var observers: [(NotificationCenter, NSObjectProtocol)] = []
  /// Closes the active sheet, then calls back exactly once.
  private var close: ((@escaping () -> Void) -> Void)?

  init(completion: @escaping (Result<String?, SensorQRFailure>) -> Void) {
    self.completion = completion
    super.init()
    timeout = Timer.scheduledTimer(withTimeInterval: 90, repeats: false) { [weak self] _ in
      self?.fail(.failed)
    }
  }

  func beginCamera(_ text: SensorQRText) {
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized:
      show(text)
    case .notDetermined:
      AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
        DispatchQueue.main.async { granted ? self?.show(text) : self?.fail(.denied) }
      }
    default:
      fail(.denied)
    }
  }

  func finish(_ value: String?) { end(.success(value)) }
  private func fail(_ error: SensorQRFailure) { end(.failure(error)) }

  private func end(_ result: Result<String?, SensorQRFailure>) {
    guard !finished else { return }
    finished = true
    timeout?.invalidate()
    observers.forEach { center, observer in center.removeObserver(observer) }
    photoLoad?.cancel()
    if let session {
      queue.async { if session.isRunning { session.stopRunning() } }
    }
    // Reply after the view is gone, so Flutter never shows a dialog behind it.
    let reply = { [completion] in completion(result) }
    guard let close = close else { return reply() }
    self.close = nil
    close(reply)
  }

  private func startCapture() {
    guard !finished, let session else { return }
    queue.async { session.startRunning() }
  }

  private func show(_ text: SensorQRText) {
    guard !finished else { return }
    guard let camera = AVCaptureDevice.default(for: .video) else { return fail(.unavailable) }
    let session = AVCaptureSession()
    let output = AVCaptureVideoDataOutput()
    output.alwaysDiscardsLateVideoFrames = true
    output.setSampleBufferDelegate(self, queue: queue)
    guard let input = try? AVCaptureDeviceInput(device: camera),
      session.canAddInput(input), session.canAddOutput(output)
    else { return fail(.unavailable) }
    session.addInput(input)
    session.addOutput(output)
    self.session = session
    guard present(session, text: text) else { return fail(.failed) }
  }

  func captureOutput(
    _ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    guard let pixels = CMSampleBufferGetImageBuffer(buffer),
      let code = try? SensorQRCodes.decode(VNImageRequestHandler(cvPixelBuffer: pixels))
    else { return }
    DispatchQueue.main.async { [weak self] in self?.finish(code) }
  }

  private func endWhen(_ name: Notification.Name, on center: NotificationCenter = .default) {
    observers.append(
      (
        center,
        center.addObserver(forName: name, object: nil, queue: .main) {
          [weak self] _ in self?.finish(nil)
        }
      ))
  }

  #if os(iOS)
    private func present(_ session: AVCaptureSession, text: SensorQRText) -> Bool {
      let controller = SensorQRViewController(session: session, text: text) { [weak self] in
        self?.finish(nil)
      }
      return presentSheet(UINavigationController(rootViewController: controller)) {
        self.startCapture()
      }
    }

    private func presentSheet(_ sheet: UIViewController, ready: @escaping () -> Void) -> Bool {
      let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        .filter { $0.activationState == .foregroundActive }
      guard
        var top = scenes.flatMap({ $0.windows }).first(where: { $0.isKeyWindow })?
          .rootViewController
      else { return false }
      while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
      guard top.presentedViewController == nil, !top.isBeingDismissed,
        top.viewIfLoaded?.window != nil else { return false }
      sheet.isModalInPresentation = true
      endWhen(UIApplication.didEnterBackgroundNotification)
      // UIKit ignores a dismissal while the presentation still animates. Hold
      // an early result until the view is up, then remove it.
      var presented = false
      var pending: (() -> Void)?
      close = { done in
        if sheet.presentingViewController == nil { return done() }
        let dismiss = { sheet.dismiss(animated: true, completion: done) }
        if presented { dismiss() } else { pending = dismiss }
      }
      top.present(sheet, animated: true) {
        presented = true
        if let dismiss = pending {
          pending = nil
          dismiss()
        } else {
          ready()
        }
      }
      return true
    }
  #else
    private func present(_ session: AVCaptureSession, text: SensorQRText) -> Bool {
      guard let parent = NSApp.windows.first(where: { $0 is MainFlutterWindow }),
        parent.attachedSheet == nil
      else { return false }
      let preview = SensorQRPreview(session: session)
      let title = NSTextField(labelWithString: text.title)
      title.font = .boldSystemFont(ofSize: 15)
      let hint = NSTextField(wrappingLabelWithString: text.hint)
      let cancel = NSButton(title: text.cancel, target: self, action: #selector(cancelled))
      cancel.keyEquivalent = "\u{1b}"
      let stack = NSStackView(views: [title, hint, preview, cancel])
      stack.orientation = .vertical
      stack.spacing = 12
      stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
      NSLayoutConstraint.activate([
        preview.widthAnchor.constraint(equalToConstant: 440),
        preview.heightAnchor.constraint(equalToConstant: 300),
      ])
      let sheet = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: true)
      sheet.isReleasedWhenClosed = false
      sheet.contentView = stack
      sheet.setContentSize(stack.fittingSize)
      endWhen(NSApplication.didHideNotification)
      endWhen(NSWorkspace.willSleepNotification, on: NSWorkspace.shared.notificationCenter)
      close = { [weak parent] done in
        parent?.endSheet(sheet)
        done()
      }
      parent.beginSheet(sheet)
      startCapture()
      return true
    }

    @objc private func cancelled() { finish(nil) }
  #endif
}

#if os(iOS)
  extension SensorQRAttempt: PHPickerViewControllerDelegate {
    func beginPhoto() {
      // The default initializer grants access to the selection alone and
      // omits library identifiers. Camera authorization is independent.
      var configuration = PHPickerConfiguration()
      configuration.filter = .images
      configuration.selectionLimit = 1
      configuration.preferredAssetRepresentationMode = .current
      let picker = PHPickerViewController(configuration: configuration)
      picker.delegate = self
      if !presentSheet(picker, ready: {}) { fail(.failed) }
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
      guard !finished, let close else { return }
      guard !results.isEmpty else { return finish(nil) }
      guard results.count == 1 else { return fail(.unreadable) }
      let provider = results[0].itemProvider
      self.close = nil
      close { [weak self] in
        guard let self, !self.finished else { return }
        self.photoLoad = provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) {
          [weak self] url, error in
          // Item providers run this callback on their own queue. Only the
          // single decoded string crosses back to the presentation thread.
          guard self != nil else { return }
          let code = autoreleasepool { () -> String? in
            guard error == nil, let url, let image = SensorQRCodes.photo(at: url) else { return nil }
            return try? SensorQRCodes.decode(VNImageRequestHandler(cgImage: image))
          }
          DispatchQueue.main.async { [weak self] in
            if let code { self?.finish(code) } else { self?.fail(.unreadable) }
          }
        }
      }
    }
  }

  private final class SensorQRViewController: UIViewController {
    private let preview: AVCaptureVideoPreviewLayer
    private let text: SensorQRText
    private let onCancel: () -> Void

    init(session: AVCaptureSession, text: SensorQRText, onCancel: @escaping () -> Void) {
      preview = AVCaptureVideoPreviewLayer(session: session)
      self.text = text
      self.onCancel = onCancel
      super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
      super.viewDidLoad()
      title = text.title
      view.backgroundColor = .black
      navigationItem.leftBarButtonItem = UIBarButtonItem(
        title: text.cancel, style: .plain, target: self, action: #selector(cancelled))
      preview.videoGravity = .resizeAspectFill
      view.layer.addSublayer(preview)
      let hint = UILabel()
      hint.text = text.hint
      hint.textColor = .white
      hint.backgroundColor = UIColor.black.withAlphaComponent(0.6)
      hint.font = .preferredFont(forTextStyle: .body)
      hint.adjustsFontForContentSizeCategory = true
      hint.numberOfLines = 0
      hint.textAlignment = .center
      hint.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(hint)
      let area = view.safeAreaLayoutGuide
      NSLayoutConstraint.activate([
        hint.leadingAnchor.constraint(equalTo: area.leadingAnchor, constant: 16),
        hint.trailingAnchor.constraint(equalTo: area.trailingAnchor, constant: -16),
        hint.bottomAnchor.constraint(equalTo: area.bottomAnchor, constant: -20),
      ])
    }

    override func viewDidLayoutSubviews() {
      super.viewDidLayoutSubviews()
      preview.frame = view.bounds
      guard let connection = preview.connection, connection.isVideoOrientationSupported else {
        return
      }
      switch view.window?.windowScene?.interfaceOrientation {
      case .landscapeLeft: connection.videoOrientation = .landscapeLeft
      case .landscapeRight: connection.videoOrientation = .landscapeRight
      case .portraitUpsideDown: connection.videoOrientation = .portraitUpsideDown
      default: connection.videoOrientation = .portrait
      }
    }

    @objc private func cancelled() { onCancel() }
  }
#else
  private final class SensorQRPreview: NSView {
    init(session: AVCaptureSession) {
      super.init(frame: .zero)
      translatesAutoresizingMaskIntoConstraints = false
      let preview = AVCaptureVideoPreviewLayer(session: session)
      preview.videoGravity = .resizeAspect
      preview.backgroundColor = NSColor.black.cgColor
      layer = preview
      wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }
  }
#endif
