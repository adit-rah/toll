#if os(iOS)
  import CoreMotion
  import Foundation
  import TollCore

  /// Which way the phone is held, for the depth in Tonight's sky (D169). The sensor runs only while
  /// someone is reading it, needs no permission, and nothing it says is kept.
  @MainActor
  public final class DeviceTilt {
    public static let shared = DeviceTilt()

    public struct Sample: Sendable {
      public let reading: SkyTilt.Reading
      /// Seconds on the sensor's own clock.
      public let time: TimeInterval
    }

    /// One for the app, as Apple asks.
    private let manager = CMMotionManager()
    private var readers: [UUID: AsyncStream<Sample>.Continuation] = [:]

    private init() {}

    /// Readings until the caller's task ends. None where there is no sensor, as in the simulator.
    public func samples(perSecond rate: Double) -> AsyncStream<Sample> {
      let (stream, reader) = AsyncStream.makeStream(
        of: Sample.self, bufferingPolicy: .bufferingNewest(1))
      guard manager.isDeviceMotionAvailable else {
        reader.finish()
        return stream
      }
      let id = UUID()
      readers[id] = reader
      reader.onTermination = { _ in
        Task { @MainActor in DeviceTilt.shared.remove(id) }
      }
      if readers.count == 1 { start(rate) }
      return stream
    }

    private func start(_ rate: Double) {
      manager.deviceMotionUpdateInterval = 1 / rate
      manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
        guard let motion else { return }
        let sample = Sample(
          reading: .init(right: motion.gravity.x, out: motion.gravity.z), time: motion.timestamp)
        MainActor.assumeIsolated {
          self?.readers.values.forEach { $0.yield(sample) }
        }
      }
    }

    private func remove(_ id: UUID) {
      readers[id] = nil
      if readers.isEmpty { manager.stopDeviceMotionUpdates() }
    }
  }
#endif
