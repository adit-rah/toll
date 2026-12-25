import Promises

/// A line set by hand stays where it was put. When the lock moves in front of it, the pages ask for
/// a new time until they're told to keep it. No part keeps that answer yet, so it's kept here.
extension OwnKey where Value == [String] {
  static var keptTimes: Self { .init("keptTimes") }
}

extension OwnState {
  static let keptTimesPart = "keptTimes"

  /// Whoever carries out `AppCommand.own` calls this. False when the command is another part's.
  public mutating func keepTime(_ command: OwnCommand) -> Bool {
    guard let kept = command.read(as: String.self, for: Self.keptTimesPart) else { return false }
    self[.keptTimes] = (self[.keptTimes] ?? []).filter { $0 != kept } + [kept]
    return true
  }
}

extension Snapshot {
  /// What "keep it" is about: this line at this time, with the lock where it is now.
  func keptName(_ line: PlanLine) -> String? {
    guard let time = line.time, let lock = plan?.line(.lock)?.time else { return nil }
    return "\(line.kind.rawValue) \(time.minutes) \(lock.minutes)"
  }

  /// An evening line set by hand that the lock now comes before, and nobody has said to keep.
  func isPassedByLock(_ line: PlanLine) -> Bool {
    let evening: [PlanLineKind] = [.lastCoffee, .freeTime, .dimLights, .tomorrowsTasks, .reminder]
    guard let usual = plan?.line(line.kind), usual.byHand, evening.contains(usual.kind),
      let time = usual.time, let lock = plan?.line(.lock)?.time,
      let unlock = plan?.line(.unlock)?.time, let name = keptName(usual)
    else { return false }
    // Clockwise from the lock: before the unlock is inside the night.
    func after(_ other: TimeOfDay) -> Int { (other.minutes - lock.minutes + 1440) % 1440 }
    return after(time) < after(unlock) && own[.keptTimes]?.contains(name) != true
  }
}
