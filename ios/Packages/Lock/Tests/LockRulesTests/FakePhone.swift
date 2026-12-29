import Foundation
import Promises

@testable import LockRules

/// An iPhone that behaves as Apple describes it: a timer is only heard while the phone is in use, a
/// start comes at the first use inside its hours, and it takes 20 at most. It can also misbehave on
/// request: refuse a timer, lose a call, or stop the program between any two steps.
class FakePhone: LockPhone {
  struct Set {
    var timer: LockTimer
    var since: Date
    var began: Date?
    var looked: Date?
  }
  enum Saved { case nothing, earlier, book, newer, unreadable, nowhere }

  var calendar: Calendar { didSet { answers = [:] } }
  var now = Date.distantPast
  /// What's on the disk. Kept as it was handed over too, because reading JSON a million times is most
  /// of a long run.
  var data: Data? {
    get {
      if kept.data == nil, let book = kept.book { kept.data = try? JSONEncoder().encode(book) }
      return kept.data
    }
    set { kept = (nil, newValue) }
  }
  private var kept: (book: LockBook?, data: Data?) = (nil, nil)
  /// Every one of this many reads goes through the disk.
  var readsFromDisk = 1
  private var reads = 0
  var saved = Saved.nothing
  var spare: LockSpare?
  /// The file this version keeps beside a newer one's.
  var mine: LockBook?
  /// What the widget would find.
  var answer: WidgetAnswer?
  /// Whether the lock before this one still holds apps shut.
  var oldShut = false
  var hadOne = false
  var timers: [String: Set] = [:]
  enum Shield { case shut, open }
  var shield = Shield.open
  var shut: [AppChoice] = []
  /// iPhone lifts every lock when this goes, and holds none without it.
  var access = Access.allowed {
    didSet { if access != .allowed { (shield, shut, oldShut) = (.open, [], false) } }
  }
  var appsReadable = true
  var daytimeAppsGone: Swift.Set<UUID> = []
  var places: [UUID: Bool] = [:]
  var ticks: Ticks?
  var id = "this phone"
  var tapped: Tapped?
  var mark = false

  var refuses: (LockTimer) -> Bool = { _ in false }
  var most = 0
  var refusedForRoom = 0
  /// Timers iPhone takes from nobody: too short, too long or already over.
  var refusedAsWrong: [String] = []
  var canWrite = true
  /// The program is stopped after this many more steps.
  var steps: Int?
  var log: [String] = []

  init(_ calendar: Calendar) { self.calendar = calendar }

  /// Another phone in the same state, to try two things from one moment.
  func copy() -> FakePhone { FakePhone(copying: self) }

  required init(copying other: FakePhone) {
    calendar = other.calendar
    now = other.now
    kept = other.kept
    saved = other.saved
    spare = other.spare
    answer = other.answer
    oldShut = other.oldShut
    timers = other.timers
    shield = other.shield
    shut = other.shut
    ticks = other.ticks
    answers = other.answers
    readsFromDisk = other.readsFromDisk
  }

  func isAlive() -> Bool {
    guard let left = steps else { return true }
    steps = left - 1
    return left > 0
  }

  func began(_ wake: LockWake, at now: Date) -> Bool {
    self.now = now
    guard isAlive() else { return false }
    defer { mark = true }
    return mark
  }
  func ended() { if isAlive() { mark = false } }

  func read() -> LockRead {
    switch saved {
    case .nowhere: return .nowhere
    case .unreadable: return .unreadable(spare)
    case .nothing: return .none(spare, hadOne: hadOne)
    case .earlier: return .earlier
    case .book, .newer:
      reads += 1
      if let book = kept.book, reads % readsFromDisk != 0 {
        return saved == .newer ? .newer(book, mine: mine) : .book(book, lost: [])
      }
      let lost = LockBook.Lost()
      let decoder = JSONDecoder()
      if let key = LockBook.lost { decoder.userInfo[key] = lost }
      guard let data, let book = try? decoder.decode(LockBook.self, from: data) else {
        return .none(spare, hadOne: true)
      }
      return saved == .newer ? .newer(book, mine: mine) : .book(book, lost: lost.parts)
    }
  }

  func peek() -> LockRead { read() }

  func write(_ book: LockBook, spare: LockSpare, beside: Bool) -> Bool {
    guard isAlive(), canWrite else { return false }
    if beside {
      mine = book
      return true
    }
    kept = (book, nil)
    self.spare = spare
    saved = .book
    return true
  }

  func write(_ spare: LockSpare) { if isAlive(), canWrite { self.spare = spare } }
  func wayOutBeside() -> String? { spare?.wayOut }
  func bareWayOut() -> String? { nil }
  func tookBareWayOut() {}

  func forget() -> Bool {
    guard isAlive(), canWrite else { return false }
    (data, spare, mine, answer, hadOne, saved) = (nil, nil, nil, nil, false, .nothing)
    return true
  }
  func removeAnswer() { if isAlive() { answer = nil } }
  func leave(_ answer: WidgetAnswer) { if isAlive(), canWrite { self.answer = answer } }

  private var aside: Data?
  func setAside() -> String? {
    guard isAlive(), saved == .unreadable else { return nil }
    (aside, data, saved, hadOne) = (data, nil, .nothing, true)
    return "aside"
  }
  func putBack(_ aside: String) {
    guard isAlive(), saved == .nothing else { return }
    (data, saved) = (self.aside, .unreadable)
  }
  func asides() -> Swift.Set<Int> { [] }
  func removeAside(_ number: Int) {}
  func isOldShut() -> Bool { oldShut }

  func runningTimers() -> [String] { Array(timers.keys) }

  func start(_ timer: LockTimer) -> Bool {
    guard isAlive() else { return true }
    if refuses(timer) { return false }
    if timers[timer.name] == nil, timers.count >= 20 {
      refusedForRoom += 1
      return false
    }
    timers[timer.name] = Set(timer: timer, since: now)
    most = max(most, timers.count)
    return true
  }

  func stop(_ names: [String]) {
    for name in names where isAlive() { timers[name] = nil }
  }

  func set(_ apps: [AppChoice]) {
    guard isAlive() else { return }
    shut = access == .allowed ? apps : []
    shield = shut.isEmpty ? .open : .shut
  }
  func isShut() -> Bool { shield == .shut }
  func set(_ apps: [AppChoice], among count: Int) { set(apps) }
  func isShut(among count: Int, for book: LockBook) -> Bool { isShut() }
  func openStrays(from count: Int) {}
  func liftOld() -> Bool {
    guard isAlive() else { return false }
    defer { oldShut = false }
    return oldShut
  }

  func reading(for book: LockBook) -> LockReading {
    LockReading(
      access: access, appsReadable: appsReadable, daytimeAppsGone: daytimeAppsGone,
      choicesAreVoid: access == .off, places: places, ticks: ticks, phone: id,
      tapped: tapped)
  }

  /// When each timer's hours that hold a moment began, and until when that's the answer. Asking the
  /// calendar every time is most of a long run.
  var answers: [String: (began: Date?, from: Date, until: Date)] = [:]

  private func began(_ timer: LockTimer, at now: Date) -> Date? {
    if let known = answers[timer.name], known.from <= now, now < known.until { return known.began }
    let on = timer.current(at: now, in: calendar)
    var until = on?.unlock
    if on == nil {
      switch timer.hours {
      case .once(let span): until = span.lock > now ? span.lock : .distantFuture
      case .daily(let from, let to):
        let night = Night(containing: now, in: calendar)
        until =
          [-1, 0, 1].compactMap {
            night.adding($0, in: calendar).span(lock: from, unlock: to, in: calendar)?.lock
          }.first { $0 > now }
      }
    }
    answers[timer.name] = (on?.lock, on?.lock ?? now, until ?? now)
    return on?.lock
  }

  /// What iPhone would call the lock for, with the phone in use at `now`.
  func calls(at now: Date) -> [LockWake] {
    var calls: [LockWake] = []
    for (name, one) in timers.sorted(by: { $0.key < $1.key }) {
      if let began = began(one.timer, at: now) {
        if one.began != began {
          calls.append(.timer(name, isStart: true))
          timers[name]?.began = began
        } else if let look = one.timer.secondLook, one.looked != began,
          now >= began + Double(look) * 60
        {
          calls.append(.timer(name, isStart: false))
          timers[name]?.looked = began
        }
      } else if one.began != nil {
        calls.append(.timer(name, isStart: false))
        timers[name]?.began = nil
      }
    }
    return calls
  }
}
