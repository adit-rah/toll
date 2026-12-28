#if canImport(CoreMotion)
  import CoreMotion
  import Observation
  import WindowEngine

  /// How the phone is held, read only while a picture that answers it is on screen.
  @MainActor @Observable public final class TiltSensor {
    public private(set) var tilt = Tilt()
    @ObservationIgnored private let motion = CMMotionManager()

    public init() {}

    public func read(_ wanted: Bool) {
      guard wanted != motion.isDeviceMotionActive else { return }
      guard wanted, motion.isDeviceMotionAvailable else {
        motion.stopDeviceMotionUpdates()
        tilt = Tilt()
        return
      }
      let seconds = 1 / Tilt.readsPerSecond
      motion.deviceMotionUpdateInterval = seconds
      motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
        guard let across = data?.gravity.x else { return }
        MainActor.assumeIsolated { self?.take(across, seconds) }
      }
    }

    private func take(_ across: Double, _ seconds: Double) {
      var next = tilt
      next.read(gravity: across, after: seconds)
      tilt = next
    }
  }
#endif
