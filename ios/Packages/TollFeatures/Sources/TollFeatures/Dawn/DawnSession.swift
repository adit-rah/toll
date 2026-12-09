import Foundation
import Observation
import TollCore
import TollData

/// One night's Dawn on screen (D123): it works out the light from the clock (`DawnLight`), sets the
/// brightness and keeps the screen awake through `DawnDevice`, checks the battery and the heat
/// (`DawnRules.check`), and says how it ended. Dark, it wakes once a minute and changes nothing on
/// screen; during the rise it steps every `stepSeconds`.
@MainActor
@Observable
final class DawnSession: Identifiable {
  let night: DawnNight
  let config: TollConfig.Dawn
  /// What the screen shows; it changes only when the phase does, so the dark part draws once.
  private(set) var phase: DawnLight.Phase
  /// The battery or the heat stopped it: the screen stays black and goes back to Auto-Lock.
  private(set) var stopped: DawnRun.Stop?
  /// The clock to the minute, for the morning's time; set by the loop, not a timeline.
  private(set) var minute: Date
  /// A tap shows the time until then.
  var shownUntil: Date?
  /// How the words turn to read upright on a stand (#207); read only while words are on screen.
  var upright = DawnUpright.portrait
  /// Seriously hot: the brightness holds here.
  @ObservationIgnored private var ceiling: Double?
  @ObservationIgnored private var loop: Task<Void, Never>?
  let clock: @MainActor () -> Date
  private let device: DawnDevice?
  private let end: @MainActor (DawnRun.Stop) -> Void
  /// The screen goes; set by whoever shows it.
  @ObservationIgnored var onFinish: @MainActor () -> Void = {}
  @ObservationIgnored private var finished = false

  /// `device` nil draws without touching the screen or the battery (demos, previews).
  init(
    night: DawnNight, config: TollConfig.Dawn, device: DawnDevice?,
    clock: @escaping @MainActor () -> Date = { Date() },
    end: @escaping @MainActor (DawnRun.Stop) -> Void
  ) {
    self.night = night
    self.config = config
    self.device = device
    self.clock = clock
    self.end = end
    let now = clock()
    phase = DawnLight.at(now, end: night.end, config: config).phase
    minute = now
  }

  /// The light the screen and the brightness follow, from the clock.
  func light(at now: Date) -> DawnLight {
    DawnLight.at(now, end: night.end, config: config).held(under: ceiling)
  }

  func begin() {
    device?.keepAwake(true)
    step()
    loop = Task { [weak self] in
      while let self, !Task.isCancelled {
        try? await Task.sleep(for: .seconds(self.pause()))
        self.step()
      }
    }
  }

  /// Back in front after a call, an alarm or Control Center: iOS may have moved the brightness, and
  /// `inactive` handed it back.
  func active() {
    guard !finished else { return }
    guard stopped == nil else {
      device?.light(0)
      return
    }
    step()
  }

  /// Something covers Dusk or it's on its way out (the home gesture, the app switcher, Control
  /// Center, a call): while its scene is still in the foreground the brightness can be set, so the
  /// person's goes back now (D134), dim in the dark part. Once in the background it can't be, and
  /// other apps would run at Dawn's brightness until the phone locks.
  func inactive() {
    guard !finished, let level = handBack else { return }
    device?.handBack(level)
  }

  /// Dusk left the front: the run is over, and iOS takes the screen back.
  func background() { finish(.closed, restore: false) }
  func leave() { finish(.left, restore: true) }
  func done() { finish(.ended, restore: true) }

  func tap() {
    shownUntil = clock().addingTimeInterval(TimeInterval(config.tapSeconds))
    watchStand()
  }

  /// The tap's words go; the morning's stay, so the stand is still read for them.
  func hide() {
    shownUntil = nil
    if phase != .morning { device?.stopWatchingStand() }
  }

  /// iOS reads how the phone stands only while asked, so Dawn asks only while words are on
  /// screen: after a tap, and in the morning's light.
  private func watchStand() {
    device?.watchStand { [weak self] stand in
      guard let self else { return }
      let next = upright.next(stand)
      if next != upright { upright = next }
    }
  }

  /// One look at the clock, the battery and the heat.
  func step() {
    let now = clock()
    minute = now
    if stopped != nil { return }
    if let device {
      switch DawnRules.check(device.power(), heat: device.heat()) {
      case .stop(let stop):
        stopped = stop
        end(stop)
        // Black at the lowest brightness, and Auto-Lock back: the phone sleeps as it would anyway.
        device.light(0)
        device.keepAwake(false)
        loop?.cancel()
        return
      case .hold: ceiling = ceiling ?? light(at: now).brightness
      case .go: ceiling = nil
      }
    }
    let light = light(at: now)
    if light.phase != phase {
      phase = light.phase
      if phase == .morning { watchStand() }
    }
    if light.phase == .over {
      done()
      return
    }
    device?.light(light.brightness)
  }

  /// Dark, until the rise or the next check; rising, every step.
  private func pause() -> Double {
    let now = clock()
    switch phase {
    case .rising: return Double(config.stepSeconds)
    case .dark:
      return max(1, min(Double(config.checkSeconds), night.dawn.timeIntervalSince(now)))
    case .morning, .over: return Double(config.checkSeconds)
    }
  }

  /// What the screen goes back to now: dim in the dark part, the person's from the rise on.
  private var handBack: Double? {
    guard let personal = device?.personal else { return nil }
    let phase = DawnLight.at(clock(), end: night.end, config: config).phase
    return DawnLight.handBack(phase, personal: personal, config: config)
  }

  private func finish(_ stop: DawnRun.Stop, restore: Bool) {
    guard !finished else { return }
    finished = true
    loop?.cancel()
    device?.stopWatchingStand()
    if stopped == nil { end(stop) }
    if restore { device?.restore(handBack) } else { device?.keepAwake(false) }
    onFinish()
  }
}
