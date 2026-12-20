#if os(iOS)
  import CoreMotion
  import Foundation
  import Observation

  /// Subtle filtered device tilt for specular bevels and sky micro-parallax. Only runs when active
  /// (never in Night mode, Low Power Mode, Reduce Motion, background, or demos). Uses device motion
  /// fusion only, which requires no motion permission prompt.
  @MainActor
  @Observable
  public final class DeviceTilt {
    public static let shared = DeviceTilt()

    public private(set) var x: Double = 0
    public private(set) var y: Double = 0

    @ObservationIgnored private let manager = CMMotionManager()
    @ObservationIgnored private var running = false
    /// Comfortable handheld viewing angle (~42 degrees).
    private static let neutralPitch: Double = 0.73
    private static let smoothing: Double = 0.16

    private init() {}

    public func setActive(
      _ active: Bool, sink: @escaping @MainActor @Sendable (Double, Double) -> Void
    ) {
      guard active else {
        stop(sink: sink)
        return
      }
      guard !running, manager.isDeviceMotionAvailable else { return }
      running = true
      manager.deviceMotionUpdateInterval = 1.0 / 30.0
      manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
        guard let motion else { return }
        let roll = motion.attitude.roll
        let pitch = motion.attitude.pitch
        MainActor.assumeIsolated {
          self?.ingest(roll: roll, pitch: pitch, sink: sink)
        }
      }
    }

    public func stop(sink: (@MainActor @Sendable (Double, Double) -> Void)? = nil) {
      if running {
        manager.stopDeviceMotionUpdates()
        running = false
      }
      if x != 0 || y != 0 {
        x = 0
        y = 0
      }
      sink?(0, 0)
    }

    private func ingest(
      roll: Double, pitch: Double, sink: @escaping @MainActor @Sendable (Double, Double) -> Void
    ) {
      guard running else { return }
      let targetX = max(-1, min(1, roll / 0.55))
      let targetY = max(-1, min(1, (pitch - Self.neutralPitch) / 0.55))
      let nx = x + (targetX - x) * Self.smoothing
      let ny = y + (targetY - y) * Self.smoothing
      guard abs(nx - x) > 0.002 || abs(ny - y) > 0.002 else { return }
      x = nx
      y = ny
      sink(nx, ny)
    }
  }
#endif
