import Foundation
import Promises
import Proof
import StandIns

@testable import LockRules

/// The real lock on a made-up iPhone, one life's worth. A bad phone also loses, delays and repeats its
/// calls, refuses and forgets timers, fills up, loses or spoils the file, and has its clock set.
/// `@unchecked`: everything it holds is only touched inside `lock`.
final class RealPhone: LockPart, @unchecked Sendable {
  let lock = NSLock()
  let phone: FakePhone
  let isBad: Bool
  /// A lock that's wrong in one way on purpose, to see the watch say so.
  private let broken: Broken?
  var dice: Dice
  var watch = RealWatch()
  private let usualHours: UsualHours
  private var isSetUp = false
  /// Seconds nobody can change. The phone's clock is this far ahead of them.
  var real = 0.0
  var ahead = 0.0
  /// Since when it's days ahead, in those seconds.
  private var wrongSince: Double?
  private var boots = 0
  private var late: [(at: Double, call: LockWake)] = []
  private var fullUntil = 0.0
  private var refusingUntil = 0.0

  /// `onIPhone` runs the lock's own code for iPhone under it, which reads a timer's hours by the clock
  /// on the wall, so an hour that comes twice or not at all can be mistaken.
  init(_ person: Person, seed: Int, isBad: Bool, broken: Broken? = nil, onIPhone: Bool = false) {
    self.isBad = isBad
    self.broken = broken
    dice = Dice(seed: UInt64(seed) &* 131 &+ 5)
    phone = onIPhone ? MadeUpIPhone(person.calendar) : FakePhone(person.calendar)
    phone.readsFromDisk = 50
    let evening = person.asleep.adding(-30).rounded(to: 10)
    usualHours = UsualHours(
      weeknights: .init(lock: evening, unlock: person.awake),
      weekend: .init(
        lock: evening.adding(person.weekendLater), unlock: person.awake.adding(person.weekendLater))
    )
  }

  var faults: [RealFault] { lock.withLock { watch.faults } }

  func chance(_ percent: Int) -> Bool { Int.random(in: 0..<100, using: &dice) < percent }
  func roll(_ below: Int) -> Int { Int.random(in: 0..<below, using: &dice) }

  func arrive(at now: Date) {
    // The lives ask once before their first day, at no time at all.
    guard now.timeIntervalSinceReferenceDate > 0 else { return }
    real = max(real, now.timeIntervalSinceReferenceDate)
    phone.ticks = Ticks(boot: "\(boots)", seconds: real)
    if real >= fullUntil { phone.canWrite = true }
    let isRefusing = real < refusingUntil
    phone.refuses = { _ in isRefusing }
    if isSetUp { return }
    isSetUp = true
    run.begin(with: LockStart(usual: nil, apps: AppChoice()), id: UUID(), at: wall)
    wake(.app, .choose(AppChoice(data: Data([1]), count: 6)))
    wake(.app, .setUsual(usualHours))
  }

  private var run: LockRun<FakePhone> { LockRun(phone, in: phone.calendar) }
  var wall: Date { Date(timeIntervalSinceReferenceDate: real + ahead) }

  @discardableResult
  func wake(_ wake: LockWake, _ ask: LockCommand? = nil, asked: Date? = nil) -> LockResult? {
    // A command that was stuck carries the time of the tap, and not of when it gets through.
    let wall = asked ?? wall
    let shutBefore = phone.isShut()
    let couldRead = RealWatch.canRead(phone)
    let hadNoTimer = phone.timers.isEmpty
    var saidLocked = false
    if case .book(let written, _) = phone.peek() {
      saidLocked = written.isAnythingOn && written.unlock?.isOpen != true
    }
    let id = UUID(
      uuidString: String(format: "%08X-0000-0000-0000-000000000000", roll(1 << 31)))
    var result = run.wake(wake, ask, id: id ?? UUID(), at: wall)
    broken?.spoil(&result, phone, run, ask, at: wall)
    let told = ask.map { "\($0)".prefix(90) } ?? ""
    let status = result?.status ?? run.status(at: wall)
    var answered = "\(status.state)"
    if case .refused(let why, _) = result?.answer { answered = "refused \(why), " + answered }
    watch.step("\(wall.ISO8601Format()) \(wake) \(told) -> \(phone.shield) \(answered)")
    watch.judge(
      phone, result, ask,
      .init(
        wasShut: shutBefore, saidLocked: saidLocked, hadNoTimer: hadNoTimer, couldRead: couldRead,
        isRefusing: real < refusingUntil),
      wake: wake, real: real, wall: wall)
    if let timer = phone.refusedAsWrong.first {
      watch.fault("a timer no iPhone takes", timer)
      phone.refusedAsWrong = []
    }
    return result
  }

  func seen() -> LockBook {
    switch phone.peek() {
    case .book(let book, _): book
    case .newer(let book, let mine): mine ?? book
    default: LockBook()
    }
  }

  /// What iPhone has to say now that the phone is in use.
  func hear() {
    for _ in 0..<10 {
      let calls = phone.calls(at: wall)
      if calls.isEmpty { break }
      for call in calls {
        guard isBad else {
          wake(call)
          continue
        }
        switch roll(100) {
        case 0..<8:
          watch.did("lost call")
          watch.step("iPhone loses \(call)")
        case 8..<16:
          watch.did("late call")
          late.append((real + Double(5 + roll(3000)), call))
        case 16..<24:
          wake(call)
          wake(call)
        default: wake(call)
        }
      }
    }
    let due = late.filter { $0.at <= real }
    late.removeAll { $0.at <= real }
    for one in due { wake(one.call) }
  }

  private let dayPlaces = [UUID(), UUID(), UUID()]

  /// Short daytime locks on several at once, most of them about to start: what people change while
  /// the phone is in their hand.
  private func byDay() {
    guard chance(10) else { return }
    let id = dayPlaces[roll(dayPlaces.count)]
    switch roll(10) {
    case 0: wake(.app, .skipDaytimeToday(id))
    case 1: wake(.app, .deleteDaytime(id))
    default:
      let time = phone.calendar.dateComponents([.hour, .minute], from: wall)
      let now = (time.hour ?? 0) * 60 + (time.minute ?? 0)
      let from = TimeOfDay(minutes: (now + 5 * (roll(30) - 3) + 1440) % 1440)
      let lock = DaytimeLock(
        id: id, name: "", weekdays: Set(1...7), from: from, to: from.adding(15 + roll(46)))
      wake(.app, .saveDaytime(lock))
    }
  }

  /// "It's urgent" within minutes of a lock's end, either side, while apps are shut: the moments one
  /// lock hands over to the next.
  private func urge(before now: Date) {
    guard isSetUp else { return }
    let status = run.status(at: wall)
    guard status.isLocked || !status.daytime.isEmpty else { return }
    let ends = status.daytime.map(\.until) + [status.span?.unlock].compactMap { $0 }
    guard let end = ends.min(), chance(40) else { return }
    let at = end.timeIntervalSinceReferenceDate - ahead + Double(roll(600) - 300)
    guard at > real, at < now.timeIntervalSinceReferenceDate else { return }
    arrive(at: Date(timeIntervalSinceReferenceDate: at))
    hear()
    wake(chance(50) ? .app : .tap, chance(25) ? .unlockForHelp : .unlock(.urgent))
  }

  private func misbehave() {
    switch roll(400) {
    case 0..<6:
      let by = Double(roll(1201) - 600) * 60
      ahead += by
      watch.clockSet()
      watch.step("the clock is set by \(Int(by / 60)) minutes")
    case 6..<10:
      phone.timers = [:]
      watch.did("forgot")
      watch.step("iPhone forgets every timer")
    case 10..<16:
      refusingUntil = real + Double(600 + roll(80_000))
      watch.did("refused")
      watch.step("iPhone refuses new timers for \(Int((refusingUntil - real) / 60)) minutes")
    case 16..<20:
      fullUntil = real + Double(600 + roll(40_000))
      phone.canWrite = false
      watch.did("full")
      watch.step("the disk is full for \(Int((fullUntil - real) / 60)) minutes")
    case 20..<22:
      phone.saved = .nothing
      phone.hadOne = true
      watch.lostTheFile()
      watch.step("the file is gone")
    case 22..<23:
      phone.data = Data("{".utf8)
      watch.lostTheFile()
      watch.step("the file is damaged")
    default: break
    }
  }

  func setClock(by seconds: Double, at now: Date) {
    lock.withLock {
      arrive(at: now)
      ahead += seconds
      wrongSince = real
      watch.clockSet()
      watch.step("the clock is set by \(Int(seconds / 3600)) hours")
    }
  }

  /// The clock reads true again, whatever was done to it. `opens` is when the night they chose ends, if
  /// by the true clock it's on.
  func putClockRight(at now: Date, opens: Date?) {
    lock.withLock {
      arrive(at: now)
      guard ahead != 0 else { return }
      if let wrongSince, let on = seen().night, on.from == nil,
        on.since.timeIntervalSinceReferenceDate - ahead > wrongSince
      {
        watch.onlyTheWrongClockBeganIt(opens: opens?.timeIntervalSinceReferenceDate, real: real)
      }
      ahead = 0
      wrongSince = nil
      watch.clockSet()
      watch.step("the clock is put right")
    }
  }

  /// Something that should be so by now, and isn't.
  func expect(_ holds: Bool, _ kind: String, _ what: String) {
    guard !holds else { return }
    lock.withLock { watch.fault(kind, what) }
  }

  func happened(_ event: PhoneEvent, at now: Date, calendar: Calendar) {
    lock.withLock {
      urge(before: now)
      arrive(at: now)
      if event != .woke { watch.step("\(wall.ISO8601Format()) \(event)") }
      if isBad {
        misbehave()
        arrive(at: now)
      }
      switch event {
      case .restarted:
        boots += 1
        watch.restarted()
        phone.ticks = Ticks(boot: "\(boots)", seconds: real)
        // Until the first unlock no file can be read, and iPhone calls all the same.
        if phone.saved == .book, chance(50) {
          phone.saved = .unreadable
          for call in phone.calls(at: wall) { wake(call) }
          if phone.saved == .unreadable { phone.saved = .book }
        }
        hear()
      case .moved(let zone):
        phone.calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
        watch.moved()
        hear()
      case .access(let on):
        phone.access = on ? .allowed : .off
        watch.accessChanged(to: phone.access)
        hear()
        // iPhone calls nothing for this; without a look the file would go on saying "locked".
        wake(.app)
      case .opened:
        // Now and then the app can't open, most often when that's what someone needs it for.
        if phone is MadeUpIPhone, chance(phone.isShut() ? 25 : 3) {
          cantOpen()
        } else {
          hear()
          wake(.app)
          byDay()
          // Someone reaches for help, with apps locked or about to be.
          if chance(3) { wake(chance(50) ? .app : .tap, .unlockForHelp) }
        }
      case .woke: hear()
      }
    }
  }

  func status(at now: Date) -> LockStatus {
    lock.withLock {
      arrive(at: now)
      // Looking is using the phone, so iPhone gets to call.
      if isSetUp { hear() }
      return run.status(at: now + ahead)
    }
  }

  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    lock.withLock {
      arrive(at: now)
      hear()
      // A page asks what a button would do before anyone presses it.
      if chance(10) {
        let held = (phone.shield, phone.data, Set(phone.timers.keys))
        _ = run.would(command, id: UUID(), at: wall)
        if held != (phone.shield, phone.data, Set(phone.timers.keys)) {
          watch.fault("asking what a command would do changed something", "\(command)")
        }
      }
      if let answer = wake(chance(50) ? .app : .tap, command)?.answer {
        // The clock steps just after a choice, by a second or by up to an hour, either way. The
        // lives' own rules know nothing of that, so only the phones they don't judge do it.
        if isBad || phone is MadeUpIPhone, chance(12) {
          let by = Double(chance(30) ? 1 + roll(59) : 60 + roll(3541)) * (chance(50) ? 1 : -1)
          ahead += by
          watch.clockSet()
          watch.step("the clock steps by \(Int(by)) seconds")
          hear()
        }
        // "It's urgent" tapped with apps already open, after either kind of unlock.
        if case .unlock = command, chance(40) {
          wake(chance(50) ? .app : .tap, .unlock(.urgent))
        }
        return answer
      }
      return .refused(.readOnly, run.status(at: wall))
    }
  }

  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    lock.withLock {
      arrive(at: now)
      let held = (phone.shield, phone.data, Set(phone.timers.keys))
      let answer = run.would(command, id: UUID(), at: wall)
      if held != (phone.shield, phone.data, Set(phone.timers.keys)) {
        watch.fault("asking what a command would do changed something", "\(command)")
      }
      return answer
    }
  }

  func nights() -> [NightRecord] { lock.withLock { seen().nights } }
  func usual() -> UsualHours? { lock.withLock { seen().usual } }
  func rules() -> NightRules { lock.withLock { seen().rules } }
  func daytime() -> [DaytimeLock] { lock.withLock { seen().daytime } }
  func places() -> [SavedPlace] { lock.withLock { seen().places } }
}

enum Broken: CaseIterable, Sendable {
  /// Lets go of a lock and says its files can't be used, with nothing wrong with them.
  case opensBlamingTheFiles
  case opensSayingNothing
  /// Says there's a fault when there's none.
  case criesWolf
  /// Never says there's a fault.
  case staysQuiet

  func spoil(
    _ result: inout LockResult?, _ phone: FakePhone, _ run: LockRun<FakePhone>,
    _ ask: LockCommand?, at now: Date
  ) {
    guard let status = result?.status else { return }
    func saying(_ state: LockState) -> LockStatus {
      LockStatus(
        state, span: status.span, apps: status.apps, unlocksLeft: status.unlocksLeft,
        version: status.version)
    }
    switch self {
    case .opensBlamingTheFiles where ask == nil && phone.isShut():
      phone.set([])
      result?.status = saying(.broken(.filesUnusable))
    case .opensSayingNothing where ask == nil && phone.isShut():
      phone.set([])
      result?.status = saying(.open)
    case .criesWolf where !phone.isShut():
      result?.status = saying(.broken(.timersRefused))
    case .staysQuiet:
      if case .broken = status.state { result?.status = saying(.open) }
    default: break
    }
  }
}
