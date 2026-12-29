import Foundation
import Synchronization

/// How long the slow things on an iPhone take, and how often each was asked. Nothing takes any time
/// until a test says so.
struct Pace: Sendable {
  enum Call: String, CaseIterable, Sendable {
    /// A file of the app's.
    case save
    /// One of the lock's own few files.
    case lockSave
    /// Waiting for whichever other program has the lock's file.
    case lockWait
    /// A question or an order that goes to another program and back.
    case screenTime
    /// Whether one of the lock's twenty shields is up.
    case shield

    var milliseconds: Int {
      switch self {
      case .save, .lockSave: 8
      case .lockWait: 30
      case .screenTime: 40
      case .shield: 5
      }
    }
  }
  enum Speed: Sendable { case atOnce, asOnAnIPhone, never }

  var speed = Speed.atOnce
  /// Those that don't come back until the test says so, however fast the others are.
  var stuck: Set<Call> = []
  var counts: [Call: Int] = [:]
  /// How many more of them get through before the app is gone, as when iPhone stops it.
  var left: Int?
  /// How many more get through before one doesn't come back until the test says so.
  var goesOn: Int?
  var isHeld = false
  var held: Call?
  /// Whoever was held, and what it has asked for since: how long that takes on an iPhone, and whether apps
  /// were shut meanwhile.
  var holder: ObjectIdentifier?
  var since: [(call: Call, wasShut: Bool)] = []
  /// Every call while apps were shut, by anyone, once this is set.
  var whileShut: [Call]?
  /// Timers whose name begins with this aren't taken yet, while Screen Time answers everything else.
  var slowTimer: String?
  /// The iPhone as it was when the app went.
  var remains: SimPhone?
  func count(_ call: Call) -> Int { counts[call] ?? 0 }
}

extension SimPhone {
  /// `isQuestion` when it changes nothing, so an app that's gone before it is one that's gone after it.
  func takeTime(_ call: Pace.Call, isQuestion: Bool = false) {
    let (speed, isHeld) = pace.withLock {
      $0.counts[call, default: 0] += 1
      if !isQuestion, let left = $0.left {
        $0.left = left > 0 ? left - 1 : nil
        if left == 0 { $0.remains = asItIs() }
      }
      let isHeld = $0.goesOn == 0
      if $0.whileShut != nil, isShut { $0.whileShut?.append(call) }
      let caller = ObjectIdentifier(Thread.current)
      if isHeld {
        ($0.isHeld, $0.held, $0.holder, $0.since) = (true, call, caller, [])
      } else if $0.holder == caller {
        $0.since.append((call, isShut))
      }
      $0.goesOn = $0.goesOn.flatMap { $0 > 0 ? $0 - 1 : nil }
      return ($0.speed, isHeld)
    }
    while isHeld, pace.withLock({ $0.isHeld }) { Thread.sleep(forTimeInterval: 0.002) }
    while pace.withLock({ $0.stuck.contains(call) }) { Thread.sleep(forTimeInterval: 0.002) }
    switch speed {
    case .atOnce: break
    case .asOnAnIPhone: Thread.sleep(forTimeInterval: Double(call.milliseconds) / 1000)
    // The end of the test lets go of whoever waits here.
    case .never:
      while pace.withLock({ $0.speed }) == .never { Thread.sleep(forTimeInterval: 0.002) }
    }
  }
  func stick(_ calls: Pace.Call...) { pace.withLock { $0.stuck = Set(calls) } }
  func setPace(_ speed: Pace.Speed) { pace.withLock { $0.speed = speed } }
  /// Another iPhone with everything on it that's on this one by now.
  func asItIs() -> SimPhone {
    let other = copied()
    let files = FileManager.default
    for name in (try? files.contentsOfDirectory(atPath: folder.path)) ?? [] {
      try? files.copyItem(
        at: folder.appendingPathComponent(name), to: other.folder.appendingPathComponent(name))
    }
    return other
  }
  func startCounting() { pace.withLock { $0.counts = [:] } }
}
