#if os(iOS)
  import Foundation
  import TollCore
  import UIKit

  /// Dawn's one adapter (D123): the screen's brightness and Auto-Lock, the battery and the heat.
  /// While Dusk is in front it may keep the screen awake and set its brightness; once it leaves,
  /// iOS takes both back, and brightness can't be set from the background (Apple's QA1751). So
  /// the person's brightness is saved before the first change and handed back as Dusk is about to
  /// leave the front and on leaving (D134), and Dawn's is set again each time Dusk is in front
  /// again, after a call or an alarm.
  @MainActor
  public final class DawnDevice {
    public static let shared = DawnDevice()

    #if DEBUG
      /// Demo launches stand in for the battery and the phone: the simulator has neither.
      public static var simulatedPower: DawnPower?
      public static var simulatedModel: String?
    #endif

    /// The person's brightness before Dawn changed it; nil when Dawn hasn't.
    private var saved: CGFloat?
    /// While the Dawn screen's words are up: who hears how the phone stands (#207).
    private var standObserver: NSObjectProtocol?
    private var standReport: (@MainActor (PhoneStand) -> Void)?

    private init() {}

    /// Reports how the phone stands now and at each change, until `stopWatchingStand`. iOS reads
    /// the stand only while asked, so Dawn asks only while it has words on screen (#207).
    public func watchStand(_ report: @escaping @MainActor (PhoneStand) -> Void) {
      standReport = report
      if standObserver == nil {
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        standObserver = NotificationCenter.default.addObserver(
          forName: UIDevice.orientationDidChangeNotification, object: nil, queue: .main
        ) { _ in
          MainActor.assumeIsolated { DawnDevice.shared.reportStand() }
        }
      }
      reportStand()
    }

    public func stopWatchingStand() {
      standReport = nil
      guard let standObserver else { return }
      NotificationCenter.default.removeObserver(standObserver)
      UIDevice.current.endGeneratingDeviceOrientationNotifications()
      self.standObserver = nil
    }

    private func reportStand() {
      let stand: PhoneStand =
        switch UIDevice.current.orientation {
        case .portrait: .portrait
        case .portraitUpsideDown: .upsideDown
        case .landscapeLeft: .topLeft
        case .landscapeRight: .topRight
        case .faceUp, .faceDown, .unknown: .flat
        @unknown default: .flat
        }
      standReport?(stand)
    }

    /// Sets the screen's brightness, 0 the lowest, saving the person's first.
    public func light(_ brightness: Double) {
      #if DEBUG
        if Self.simulatedPower != nil { return }
      #endif
      guard let screen else { return }
      if saved == nil { saved = screen.brightness }
      screen.brightness = CGFloat(min(1, max(0, brightness)))
    }

    /// Keeps the screen on while Dusk is in front, or gives it back to Auto-Lock.
    public func keepAwake(_ on: Bool) {
      UIApplication.shared.isIdleTimerDisabled = on
    }

    /// The person's brightness from before Dawn changed it; nil when Dawn hasn't.
    public var personal: Double? { saved.map { Double($0) } }

    /// Sets the brightness Dawn hands the screen back at (`DawnLight.handBack`), keeping the
    /// person's saved for when Dawn is in front again. Nothing when Dawn hasn't changed it. Only
    /// while Dusk's scene is still in the foreground: from the background iOS restores the
    /// brightness itself when the phone locks.
    public func handBack(_ brightness: Double) {
      guard saved != nil, let screen else { return }
      screen.brightness = CGFloat(min(1, max(0, brightness)))
    }

    /// Hands the screen back for good: Auto-Lock, and `brightness`, or the person's own.
    public func restore(_ brightness: Double? = nil) {
      keepAwake(false)
      if let level = brightness ?? personal { handBack(level) }
      saved = nil
    }

    public func power() -> DawnPower {
      #if DEBUG
        if let simulated = Self.simulatedPower { return simulated }
      #endif
      let device = UIDevice.current
      device.isBatteryMonitoringEnabled = true
      let level = device.batteryLevel
      return DawnPower(
        level: level < 0 ? nil : Double(level),
        charging: device.batteryState == .charging || device.batteryState == .full)
    }

    public func heat() -> DawnHeat {
      switch ProcessInfo.processInfo.thermalState {
      case .nominal: .nominal
      case .fair: .fair
      case .serious: .serious
      case .critical: .critical
      @unknown default: .serious
      }
    }

    /// Whether this phone's black is dark: not one of `dawn.lcdModels`.
    public func oled(_ config: TollConfig = .defaults) -> Bool {
      !config.dawn.lcdModels.contains(Self.model)
    }

    /// The model identifier, as `utsname` gives it, or the simulated phone's.
    static var model: String {
      #if DEBUG
        if let simulatedModel { return simulatedModel }
      #endif
      if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
        return simulated
      }
      var info = utsname()
      uname(&info)
      return withUnsafeBytes(of: &info.machine) { bytes in
        String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
      }
    }

    private var screen: UIScreen? {
      UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.screen }.first
    }
  }
#endif
