import Foundation
import Promises
import Synchronization

@testable import LockDevice
@testable import LockRules

/// The app's own lock on a made-up iPhone, before anything is set up. A test can write its nights.
final class NewLock: LockPart {
  private struct Kept {
    var nights: [NightRecord] = []
    var sent: [LockCommand] = []
    var refused: [LockAnswer.Refusal] = []
    /// What it says to everything from now on.
    var refusal: LockAnswer.Refusal?
  }
  let iPhone: MadeIPhone
  private let kept: Mutex<Kept>

  init(_ zone: String) {
    iPhone = MadeIPhone(zone)
    iPhone.begin()
    kept = Mutex(Kept())
  }
  init(copying other: NewLock) {
    iPhone = MadeIPhone(copying: other.iPhone)
    kept = Mutex(other.kept.withLock { $0 })
  }

  var calendar: Calendar { iPhone.calendar }
  var sent: [LockCommand] { kept.withLock { $0.sent } }
  var refused: [LockAnswer.Refusal] { kept.withLock { $0.refused } }
  func refuse(_ why: LockAnswer.Refusal) { kept.withLock { $0.refusal = why } }
  func record(_ record: NightRecord) { kept.withLock { $0.nights.append(record) } }

  /// For a moment still to come: what this phone will say if nobody touches it until then.
  func status(at now: Date) -> LockStatus {
    iPhone.status(at: now)
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    let later = MadeIPhone(copying: iPhone)
    later.live(to: now)
    return later.run.would(command, id: UUID(), at: now)
  }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    iPhone.live(to: now)
    if let why = kept.withLock({ $0.refusal }) {
      kept.withLock {
        $0.sent.append(command)
        $0.refused.append(why)
      }
      return .refused(why, status(at: now))
    }
    let answer = iPhone.hear(.app, command)
    kept.withLock {
      $0.sent.append(command)
      if case .refused(let why, _) = answer { $0.refused.append(why) }
    }
    return answer ?? .refused(.readOnly, status(at: now))
  }
  func nights() -> [NightRecord] { kept.withLock { $0.nights } }
  func usual() -> UsualHours? { iPhone.book.usual }
  func rules() -> NightRules { iPhone.book.rules }
  func daytime() -> [DaytimeLock] { [] }
  func places() -> [SavedPlace] { [] }

  /// Someone opens the app, and it looks at the lock.
  func opened(at now: Date) {
    iPhone.live(to: now)
    iPhone.hear(.app)
  }
  func isShut(at now: Date) -> Bool {
    let later = MadeIPhone(copying: iPhone)
    later.live(to: now)
    return later.isShut
  }

  /// When apps are really shut from now on, if nobody touches the phone.
  func shut(until end: Date) -> [Span] {
    let later = MadeIPhone(copying: iPhone)
    later.live(to: end)
    return later.wasShut
  }
}

extension LockStatus {
  var isPaused: Bool { if case .paused = state { true } else { false } }
}

/// An iPhone in constant use: every timer the lock sets is heard on the minute.
final class MadeIPhone: ScreenTime, LockDisk, Sendable {
  private struct State {
    var calendar: Calendar
    var access = Access.allowed
    var now: Date?
    var files: [String: Data] = [:]
    /// How often each was written. A real one is a new file each time.
    var writes: [String: Int] = [:]
    var shields: Set<String> = []
    var timers: [String: TimerHours] = [:]
    /// Set inside their own hours, and iPhone starts those at once.
    var starting: [String] = []
    var shutSince: Date?
    var wasShut: [Span] = []
    /// What the lock said when it was last asked. Everyone asks at the same moment, many times over.
    var said: (at: Date, status: LockStatus)?
    /// The same phone further on, untouched. Later questions go on from there, not from the start.
    var ahead: MadeIPhone?
  }
  private let state: Mutex<State>

  init(_ zone: String) {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
    state = Mutex(State(calendar: calendar))
  }
  init(copying other: MadeIPhone) {
    var copy = other.state.withLock { $0 }
    copy.wasShut = []
    (copy.said, copy.ahead) = (nil, nil)
    state = Mutex(copy)
  }

  var calendar: Calendar {
    get { state.withLock { $0.calendar } }
    set { change { $0.calendar = newValue } }
  }
  /// iPhone lifts every lock when this goes.
  var access: Access {
    get { state.withLock { $0.access } }
    set {
      change {
        $0.access = newValue
        if newValue != .allowed { $0.shields = [] }
      }
    }
  }
  var now: Date? { state.withLock { $0.now } }
  var isShut: Bool { state.withLock { !$0.shields.isEmpty } }
  var wasShut: [Span] {
    state.withLock { state in
      guard let since = state.shutSince, let now = state.now, since < now else {
        return state.wasShut
      }
      return state.wasShut + [Span(lock: since, unlock: now)]
    }
  }

  func status(at now: Date) -> LockStatus {
    if let said = state.withLock({ $0.said }), said.at == now { return said.status }
    var phone = self
    if let seen = self.now, now > seen {
      let ahead = state.withLock { $0.ahead }
      phone = ahead.flatMap { ($0.now ?? now) < now ? $0 : nil } ?? MadeIPhone(copying: self)
      phone.live(to: now)
    }
    let status = phone.run.status(at: now)
    state.withLock {
      $0.said = (now, status)
      if phone !== self { $0.ahead = phone }
    }
    return status
  }

  /// Whatever changes the phone, the lock is asked again after it.
  private func change<Answer>(_ body: (inout State) -> Answer) -> Answer {
    state.withLock {
      ($0.said, $0.ahead) = (nil, nil)
      return body(&$0)
    }
  }

  // MARK: The lock on it

  private var lock: PhoneLock {
    var known = PhoneLock.Known()
    (known.phone, known.access) = ("this", access)
    return PhoneLock(self, self, in: calendar, known)
  }
  var run: LockRun<PhoneLock> { LockRun(lock, in: calendar) }
  var book: LockBook { if case .book(let book, _) = lock.peek() { book } else { LockBook() } }

  func begin() {
    run.begin(with: LockStart(usual: nil, apps: AppChoice()), id: UUID(), at: .distantPast)
  }

  @discardableResult
  func hear(_ wake: LockWake, _ command: LockCommand? = nil) -> LockAnswer? {
    guard let now else { return nil }
    let answer = run.wake(wake, command, id: UUID(), at: now)?.answer
    while let name = state.withLock({ $0.starting.popLast() }) {
      run.wake(.timer(name, isStart: true), id: UUID(), at: now)
    }
    state.withLock { state in
      if state.shields.isEmpty, let since = state.shutSince {
        if since < now { state.wasShut.append(Span(lock: since, unlock: now)) }
        state.shutSince = nil
      } else if !state.shields.isEmpty, state.shutSince == nil {
        state.shutSince = now
      }
    }
    return answer
  }

  func live(to end: Date) {
    while let now, let next = nextCall(after: now), next.at <= end {
      change { $0.now = next.at }
      for call in next.calls { hear(call) }
    }
    change { $0.now = end }
  }

  /// The next minute iPhone calls the lock, and every call it makes then.
  private func nextCall(after now: Date) -> (at: Date, calls: [LockWake])? {
    let all = state.withLock { $0.timers }.flatMap { name, hours in
      let end = next(hours.end, after: now)
      let warning = Double((hours.warning ?? 0) * 60)
      return [
        (next(hours.start, after: now), LockWake.timer(name, isStart: true)),
        (end, .timer(name, isStart: false)),
        (next(hours.end, after: now + warning).map { $0 - warning }, .timer(name, isStart: false)),
      ]
    }
    guard let first = all.compactMap(\.0).min() else { return nil }
    return (first, all.filter { $0.0 == first }.map(\.1))
  }

  /// A time by the clock on the wall comes every day, and a date once. No clock changes in January.
  private func next(_ time: DateComponents, after now: Date) -> Date? {
    if time.day != nil { return calendar.date(from: time).flatMap { $0 > now ? $0 : nil } }
    let wall = Double(((time.hour ?? 0) * 60 + (time.minute ?? 0)) * 60)
    let first = calendar.startOfDay(for: now) + wall
    return first > now ? first : first + 86_400
  }

  // MARK: What Apple gives it

  func timers() -> [String] { state.withLock { Array($0.timers.keys) } }
  func start(_ name: String, _ hours: TimerHours) -> Bool {
    guard let now else { return false }
    let isInside =
      if hours.repeats {
        next(hours.end, after: now) ?? now < next(hours.start, after: now) ?? now
      } else {
        next(hours.start, after: now) == nil && next(hours.end, after: now) != nil
      }
    change {
      $0.timers[name] = hours
      if isInside { $0.starting.append(name) }
    }
    return true
  }
  func stop(_ names: [String]) {
    change { state in for name in names { state.timers[name] = nil } }
  }
  func shut(_ shield: String, _ apps: AppChoice) {
    change { if $0.access == .allowed { $0.shields.insert(shield) } }
  }
  func open(_ shield: String) { change { _ = $0.shields.remove(shield) } }
  func isShut(_ shield: String) -> Bool { state.withLock { $0.shields.contains(shield) } }
  func canRead(_ apps: AppChoice) -> Bool { apps.data != nil }

  func look(at name: String) -> OnDisk {
    state.withLock { $0.files[name].map(OnDisk.data) ?? .nothing }
  }
  func put(_ data: Data, at name: String) -> Bool {
    change {
      $0.files[name] = data
      $0.writes[name, default: 0] += 1
    }
    return true
  }
  func remove(_ name: String) { change { $0.files[name] = nil } }
  func move(_ name: String, to other: String) -> Bool {
    change { state in
      guard let data = state.files.removeValue(forKey: name) else { return false }
      state.files[other] = data
      state.writes[other, default: 0] += 1
      return true
    }
  }
  func stamp(of name: String) -> Stamp {
    state.withLock { state in state.files[name] == nil ? .none : .file([state.writes[name] ?? 0]) }
  }
  func hasEarlierLock() -> Bool { false }
}
