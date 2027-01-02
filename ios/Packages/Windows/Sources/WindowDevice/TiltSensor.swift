#if canImport(CoreMotion) && os(iOS)
  import CoreMotion
  import Observation
  import WindowEngine

  /// How the phone is held, read only while a picture that answers it is on screen. There's one for the
  /// app: with one for each page, the view jumped back as a page changed.
  @MainActor @Observable public final class TiltSensor {
    public static let shared = TiltSensor()
    public private(set) var lean = 0.0
    @ObservationIgnored private var tilt = Tilt()
    @ObservationIgnored private var readers: Set<ObjectIdentifier> = []
    @ObservationIgnored private let motion = CMMotionManager()

    public func read(_ wanted: Bool, by reader: Reader) {
      if wanted {
        readers.insert(ObjectIdentifier(reader))
      } else {
        readers.remove(ObjectIdentifier(reader))
      }
      guard !readers.isEmpty, motion.isDeviceMotionAvailable else {
        return motion.stopDeviceMotionUpdates()
      }
      guard !motion.isDeviceMotionActive else { return }
      let seconds = 1 / Tilt.readsPerSecond
      motion.deviceMotionUpdateInterval = seconds
      motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
        guard let across = data?.gravity.x else { return }
        MainActor.assumeIsolated { self?.take(across, seconds) }
      }
    }

    private func take(_ across: Double, _ seconds: Double) {
      tilt.read(gravity: across, after: seconds)
      // Said only when it has changed: whoever shows it is drawn again each time.
      if tilt.lean != lean { lean = tilt.lean }
    }
  }
#elseif canImport(SwiftUI)
  import WindowEngine

  /// A Mac runs the tests and is held by nobody.
  @MainActor public final class TiltSensor {
    public static let shared = TiltSensor()
    public let lean = 0.0
    public func read(_ wanted: Bool, by reader: Reader) {}
  }
#endif

#if canImport(SwiftUI)
  extension TiltSensor {
    /// A picture that answers the tilt.
    public final class Reader {
      public init() {}
    }
  }
#endif
