import Carbon
import Cocoa
import FlutterMacOS

private let kMuseCueHotkeySignature: OSType = 0x4D534351 // 'MSCQ'

private func museCueHotkeyHandler(
  nextHandler: EventHandlerCallRef?,
  event: EventRef?,
  userData: UnsafeMutableRawPointer?
) -> OSStatus {
  guard let event = event else { return noErr }
  var hotKeyID = EventHotKeyID()
  let status = GetEventParameter(
    event,
    EventParamName(kEventParamDirectObject),
    EventParamType(typeEventHotKeyID),
    nil,
    MemoryLayout<EventHotKeyID>.size,
    nil,
    &hotKeyID
  )
  if status == noErr, hotKeyID.signature == kMuseCueHotkeySignature {
    DispatchQueue.main.async {
      MainFlutterWindow.shared?.handleCarbonHotkey(id: hotKeyID.id)
    }
  }
  return noErr
}

class MainFlutterWindow: NSWindow {
  static weak var shared: MainFlutterWindow?

  private weak var flutterVC: FlutterViewController?
  private var desktopChannel: FlutterMethodChannel?
  private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
  private var hotKeyActionMap: [UInt32: String] = [:]
  private var hotKeyEventHandler: EventHandlerRef?
  private var boundsObservers: [NSObjectProtocol] = []
  private var suppressBoundsEvents = false
  private var allowTopOverlap = false
  private var desiredAlwaysOnTop = false

  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { true }

  override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
    if allowTopOverlap {
      return frameRect
    }
    return super.constrainFrameRect(frameRect, to: screen)
  }

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.flutterVC = flutterViewController
    self.appearance = NSAppearance(named: .darkAqua)
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.minSize = NSSize(width: 320, height: 110)

    RegisterGeneratedPlugins(registry: flutterViewController)
    MainFlutterWindow.shared = self
    setupDesktopWindowChannel(messenger: flutterViewController.engine.binaryMessenger)
    setupBoundsObservers()

    super.awakeFromNib()
  }

  deinit {
    unregisterAllHotkeys()
    for obs in boundsObservers {
      NotificationCenter.default.removeObserver(obs)
    }
  }

  private func setupBoundsObservers() {
    let nc = NotificationCenter.default
    let moveObs = nc.addObserver(
      forName: NSWindow.didMoveNotification,
      object: self,
      queue: .main
    ) { [weak self] _ in
      self?.emitBoundsChanged()
    }
    let resizeObs = nc.addObserver(
      forName: NSWindow.didResizeNotification,
      object: self,
      queue: .main
    ) { [weak self] _ in
      self?.emitBoundsChanged()
    }
    boundsObservers = [moveObs, resizeObs]
  }

  private func emitBoundsChanged() {
    guard !suppressBoundsEvents else { return }
    desktopChannel?.invokeMethod("onWindowBoundsChanged", arguments: currentBoundsDict())
  }

  private func primaryScreenMaxY() -> CGFloat {
    return NSScreen.screens.first?.frame.maxY ?? self.frame.maxY
  }

  private func currentBoundsDict() -> [String: Any] {
    let f = self.frame
    let maxY = primaryScreenMaxY()
    let displayId = screenIdentifier(self.screen ?? NSScreen.main)
    return [
      "x": Double(f.origin.x),
      "y": Double(maxY - f.maxY),
      "width": Double(f.size.width),
      "height": Double(f.size.height),
      "displayId": displayId,
    ]
  }

  private func screenIdentifier(_ screen: NSScreen?) -> String {
    guard let screen = screen else { return "primary" }
    if screen == NSScreen.screens.first { return "primary" }
    if let num = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
      return "screen_\(num.intValue)"
    }
    return "screen_\(Int(screen.frame.origin.x))_\(Int(screen.frame.origin.y))"
  }

  private func findScreen(id: String?) -> NSScreen? {
    guard let id = id, !id.isEmpty else { return self.screen ?? NSScreen.main ?? NSScreen.screens.first }
    if id == "primary" { return NSScreen.screens.first ?? NSScreen.main }
    return NSScreen.screens.first(where: { screenIdentifier($0) == id }) ?? NSScreen.screens.first
  }

  private func applyWindowBounds(x: Double, y: Double, width: Double, height: Double) {
    let maxY = primaryScreenMaxY()
    let clampedW = max(320.0, width)
    let clampedH = max(110.0, height)
    let nsY = maxY - CGFloat(y) - CGFloat(clampedH)
    let rect = NSRect(x: CGFloat(x), y: nsY, width: CGFloat(clampedW), height: CGFloat(clampedH))
    suppressBoundsEvents = true
    self.setFrame(rect, display: true, animate: false)
    suppressBoundsEvents = false
  }

  private func setTransparentBackground(enabled: Bool) {
    self.isOpaque = !enabled
    self.backgroundColor = enabled ? .clear : .windowBackgroundColor
    self.hasShadow = !enabled
    // Critical for macOS Flutter Metal surface transparency:
    self.flutterVC?.backgroundColor = enabled ? .clear : .windowBackgroundColor
    if let view = self.contentViewController?.view {
      view.wantsLayer = true
      view.layer?.isOpaque = !enabled
      view.layer?.backgroundColor = enabled ? NSColor.clear.cgColor : nil
    }
    self.contentView?.wantsLayer = true
    self.contentView?.layer?.isOpaque = !enabled
    self.contentView?.layer?.backgroundColor = enabled ? NSColor.clear.cgColor : nil
    self.invalidateShadow()
  }

  private func applyEffectiveLevel() {
    if allowTopOverlap {
      // Strictly above the macOS menu bar so the window can truly wrap the notch.
      self.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
    } else {
      self.level = desiredAlwaysOnTop ? .floating : .normal
    }
  }

  private func setWindowStyle(mode: String) {
    suppressBoundsEvents = true
    defer { suppressBoundsEvents = false }

    if mode != "topDocked" {
      allowTopOverlap = false
      applyEffectiveLevel()
    }

    if mode == "normal" {
      // Integrated dark full-size content view: red/yellow/green traffic lights
      // blend seamlessly into MuseCue's dark top titlebar strip.
      self.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
      self.titleVisibility = .hidden
      self.titlebarAppearsTransparent = true
      self.isMovableByWindowBackground = false
      self.standardWindowButton(.closeButton)?.isHidden = false
      self.standardWindowButton(.miniaturizeButton)?.isHidden = false
      self.standardWindowButton(.zoomButton)?.isHidden = false
      self.collectionBehavior = [.fullScreenPrimary]
    } else {
      // Borderless + resizable removes ALL macOS titlebar constraints so the
      // window can sit flush at physical y = 0 and wrap around the MacBook notch.
      self.styleMask = [.borderless, .resizable]
      self.isMovableByWindowBackground = false
      self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
    }
  }

  private func getDisplaysInfo() -> [[String: Any]] {
    let maxY = primaryScreenMaxY()
    var result: [[String: Any]] = []
    for (index, screen) in NSScreen.screens.enumerated() {
      let f = screen.frame
      let vf = screen.visibleFrame
      var hasNotch = false
      var safeTopInset = 0.0
      if #available(macOS 12.0, *) {
        safeTopInset = Double(screen.safeAreaInsets.top)
        hasNotch = safeTopInset > 0
      }
      result.append([
        "id": screenIdentifier(screen),
        "isPrimary": index == 0,
        "x": Double(f.origin.x),
        "y": Double(maxY - f.maxY),
        "width": Double(f.size.width),
        "height": Double(f.size.height),
        "visibleX": Double(vf.origin.x),
        "visibleY": Double(maxY - vf.maxY),
        "visibleWidth": Double(vf.size.width),
        "visibleHeight": Double(vf.size.height),
        "hasNotch": hasNotch,
        "safeTopInset": safeTopInset,
      ])
    }
    return result
  }

  private func dockToTop(
    displayId: String?,
    width: Double,
    height: Double,
    notchAlignment: String,
    horizontalOffset: Double
  ) -> [String: Any] {
    guard let screen = findScreen(id: displayId) else {
      return currentBoundsDict()
    }
    let f = screen.frame
    let vf = screen.visibleFrame
    let clampedW = min(max(320.0, width), Double(f.size.width))
    let clampedH = min(max(110.0, height), Double(f.size.height))

    var safeTop: CGFloat = 0
    if #available(macOS 12.0, *) {
      safeTop = screen.safeAreaInsets.top
    }
    let menuBarHeight = max(safeTop, f.maxY - vf.maxY)

    var targetTopNS = f.maxY - menuBarHeight
    var overlapTop = false
    if notchAlignment == "aroundNotch" {
      // Flush with physical top edge (y = 0) completely covering menu bar & wrapping notch.
      targetTopNS = f.maxY
      overlapTop = true
    }

    allowTopOverlap = overlapTop
    applyEffectiveLevel()

    var targetX = f.midX - CGFloat(clampedW) / 2.0 + CGFloat(horizontalOffset)
    targetX = max(f.minX, min(targetX, f.maxX - CGFloat(clampedW)))
    let targetY = targetTopNS - CGFloat(clampedH)

    suppressBoundsEvents = true
    self.setFrame(
      NSRect(x: targetX, y: targetY, width: CGFloat(clampedW), height: CGFloat(clampedH)),
      display: true,
      animate: false
    )
    if self.isVisible {
      self.orderFrontRegardless()
    }
    suppressBoundsEvents = false
    return currentBoundsDict()
  }

  func handleCarbonHotkey(id: UInt32) {
    if let action = hotKeyActionMap[id] {
      desktopChannel?.invokeMethod("onGlobalHotkey", arguments: ["action": action])
    }
  }

  private func registerDefaultGlobalHotkeys() {
    unregisterAllHotkeys()

    var eventSpec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard),
      eventKind: UInt32(kEventHotKeyPressed)
    )
    InstallEventHandler(
      GetApplicationEventTarget(),
      museCueHotkeyHandler,
      1,
      &eventSpec,
      nil,
      &hotKeyEventHandler
    )

    let mods = UInt32(cmdKey | shiftKey)
    let bindings: [(UInt32, UInt32, String)] = [
      (1, UInt32(kVK_Space), "togglePlayPause"),
      (2, UInt32(kVK_ANSI_P), "toggleClickThrough"),
      (3, UInt32(kVK_ANSI_H), "toggleVisibility"),
      (4, UInt32(kVK_ANSI_M), "cycleWindowMode"),
    ]

    for (id, keyCode, action) in bindings {
      var ref: EventHotKeyRef?
      let hkID = EventHotKeyID(signature: kMuseCueHotkeySignature, id: id)
      let status = RegisterEventHotKey(
        keyCode,
        mods,
        hkID,
        GetApplicationEventTarget(),
        0,
        &ref
      )
      if status == noErr, let ref = ref {
        hotKeyRefs[id] = ref
        hotKeyActionMap[id] = action
      }
    }
  }

  private func unregisterAllHotkeys() {
    for (_, ref) in hotKeyRefs {
      UnregisterEventHotKey(ref)
    }
    hotKeyRefs.removeAll()
    hotKeyActionMap.removeAll()
    if let handler = hotKeyEventHandler {
      RemoveEventHandler(handler)
      hotKeyEventHandler = nil
    }
  }

  private func setupDesktopWindowChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.turnmuse.musecue/desktop_window",
      binaryMessenger: messenger
    )
    self.desktopChannel = channel

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "DEALLOCATED", message: "Window unavailable", details: nil))
        return
      }
      let args = call.arguments as? [String: Any] ?? [:]

      switch call.method {
      case "setTransparentBackground":
        let enabled = args["enabled"] as? Bool ?? false
        self.setTransparentBackground(enabled: enabled)
        result(true)

      case "setAlwaysOnTop":
        let enabled = args["enabled"] as? Bool ?? false
        self.desiredAlwaysOnTop = enabled
        self.applyEffectiveLevel()
        result(true)

      case "setExcludeFromCapture":
        let enabled = args["enabled"] as? Bool ?? false
        self.sharingType = enabled ? .none : .readOnly
        result(true)

      case "setClickThrough":
        let enabled = args["enabled"] as? Bool ?? false
        self.ignoresMouseEvents = enabled
        result(true)

      case "setWindowStyle":
        let mode = args["mode"] as? String ?? "normal"
        self.setWindowStyle(mode: mode)
        result(true)

      case "setWindowBounds":
        let x = (args["x"] as? NSNumber)?.doubleValue ?? Double(self.frame.origin.x)
        let y = (args["y"] as? NSNumber)?.doubleValue ?? Double(self.primaryScreenMaxY() - self.frame.maxY)
        let w = (args["width"] as? NSNumber)?.doubleValue ?? Double(self.frame.size.width)
        let h = (args["height"] as? NSNumber)?.doubleValue ?? Double(self.frame.size.height)
        self.applyWindowBounds(x: x, y: y, width: w, height: h)
        result(self.currentBoundsDict())

      case "getWindowBounds":
        result(self.currentBoundsDict())

      case "getDisplaysInfo":
        result(self.getDisplaysInfo())

      case "dockToTop":
        let displayId = args["displayId"] as? String
        let w = (args["width"] as? NSNumber)?.doubleValue ?? 680.0
        let h = (args["height"] as? NSNumber)?.doubleValue ?? 210.0
        let notchAlignment = args["notchAlignment"] as? String ?? "belowNotch"
        let horizontalOffset = (args["horizontalOffset"] as? NSNumber)?.doubleValue ?? 0.0
        result(self.dockToTop(
          displayId: displayId,
          width: w,
          height: h,
          notchAlignment: notchAlignment,
          horizontalOffset: horizontalOffset
        ))

      case "startWindowDrag":
        if let event = NSApp.currentEvent {
          self.performDrag(with: event)
        }
        result(true)

      case "setVisible":
        let visible = args["visible"] as? Bool ?? true
        if visible {
          self.makeKeyAndOrderFront(nil)
          NSApp.activate(ignoringOtherApps: true)
        } else {
          self.orderOut(nil)
        }
        result(self.isVisible)

      case "toggleVisibility":
        if self.isVisible {
          self.orderOut(nil)
        } else {
          self.makeKeyAndOrderFront(nil)
          NSApp.activate(ignoringOtherApps: true)
        }
        result(self.isVisible)

      case "registerGlobalHotkeys":
        self.registerDefaultGlobalHotkeys()
        result(true)

      case "unregisterGlobalHotkeys":
        self.unregisterAllHotkeys()
        result(true)

      case "checkAccessibilityPermission":
        result(AXIsProcessTrusted())

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
