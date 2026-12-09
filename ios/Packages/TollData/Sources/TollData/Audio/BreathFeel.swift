#if os(iOS)
  import CoreHaptics
  import Foundation
  import Observation
  import TollCore
  import UIKit

  /// Breathing without sound (D140): Before bed's breath felt instead of heard, one slow swell
  /// through each in-breath (`Breath.swells`), for the same minutes as the tone. iOS plays haptics
  /// only while the app is in front, so Dusk keeps the screen awake while it runs, and it ends if
  /// Dusk leaves the screen. Nothing is drawn for it: the page doesn't move.
  @MainActor
  @Observable
  public final class BreathFeel {
    public static let shared = BreathFeel()

    /// When it ends, while it runs; nil once it has stopped.
    public private(set) var endsAt: Date?
    @ObservationIgnored private var engine: CHHapticEngine?
    @ObservationIgnored private var player: (any CHHapticPatternPlayer)?
    @ObservationIgnored private var ending: Task<Void, Never>?
    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    private init() {}

    public var playing: Bool { endsAt != nil }

    /// Whether this phone can play it at all; without, the page keeps the tone.
    public static var available: Bool { CHHapticEngine.capabilitiesForHardware().supportsHaptics }

    /// Starts from the bottom of a breath; one already running starts over.
    public func start(_ breath: Breath, config: TollConfig.Helpers = TollConfig.defaults.helpers) {
      halt()
      guard Self.available, let engine = try? CHHapticEngine() else { return }
      engine.playsHapticsOnly = true
      engine.isAutoShutdownEnabled = false
      guard let pattern = try? Self.pattern(breath, config: config),
        (try? engine.start()) != nil,
        let player = try? engine.makePlayer(with: pattern),
        (try? player.start(atTime: CHHapticTimeImmediate)) != nil
      else {
        engine.stop()
        return
      }
      self.engine = engine
      self.player = player
      endsAt = Date().addingTimeInterval(breath.length)
      // The screen stays awake while it runs: iOS stops haptics once Dusk isn't in front.
      UIApplication.shared.isIdleTimerDisabled = true
      ending = Task { [weak self] in
        try? await Task.sleep(for: .seconds(breath.length + 0.5))
        guard !Task.isCancelled else { return }
        self?.halt()
      }
      // Leaving the screen ends it, and it doesn't come back on return.
      observer = NotificationCenter.default.addObserver(
        forName: UIApplication.willResignActiveNotification, object: nil, queue: .main
      ) { [weak self] _ in
        MainActor.assumeIsolated { self?.halt() }
      }
      // Core Haptics calls it on its own queue, so it only hops to the main actor.
      engine.stoppedHandler = { @Sendable [weak self] _ in
        Task { @MainActor in self?.halt() }
      }
    }

    public func stop() { halt() }

    private func halt() {
      ending?.cancel()
      ending = nil
      if let observer { NotificationCenter.default.removeObserver(observer) }
      observer = nil
      try? player?.stop(atTime: CHHapticTimeImmediate)
      player = nil
      engine?.stoppedHandler = { @Sendable _ in }
      engine?.stop()
      engine = nil
      if endsAt != nil { UIApplication.shared.isIdleTimerDisabled = false }
      endsAt = nil
    }

    /// One continuous event a swell, its strength drawn by the in-breath's own curve.
    private static func pattern(_ breath: Breath, config: TollConfig.Helpers) throws
      -> CHHapticPattern
    {
      let curve = breath.swellCurve(points: 8)
      var events: [CHHapticEvent] = []
      var curves: [CHHapticParameterCurve] = []
      for swell in breath.swells(peak: config.swellIntensity) {
        events.append(
          CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
              CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(swell.peak)),
              CHHapticEventParameter(
                parameterID: .hapticSharpness, value: Float(config.swellSharpness)),
            ],
            relativeTime: swell.start, duration: swell.length))
        curves.append(
          CHHapticParameterCurve(
            parameterID: .hapticIntensityControl,
            controlPoints: curve.map {
              CHHapticParameterCurve.ControlPoint(
                relativeTime: swell.start + $0.time * swell.length, value: Float($0.value))
            },
            relativeTime: 0))
      }
      return try CHHapticPattern(events: events, parameterCurves: curves)
    }
  }
#endif
