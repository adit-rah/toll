import Foundation
import Promises
import Synchronization

@testable import LockRules

/// The lock's own rules, over a phone that does what it's told.
private final class PlainPhone: LockPhone {
  var book: LockBook?
  var spare: LockSpare?
  var timers: Set<String> = []
  var shut: [AppChoice] = []

  func began(_ wake: LockWake, at now: Date) -> Bool { false }
  func ended() {}
  func read() -> LockRead { book.map { .book($0, lost: []) } ?? .none(spare, hadOne: false) }
  func peek() -> LockRead { read() }
  func write(_ book: LockBook, spare: LockSpare, beside: Bool) -> Bool {
    (self.book, self.spare) = (book, spare)
    return true
  }
  func forget() -> Bool {
    (book, spare) = (nil, nil)
    return true
  }
  func setAside() -> String? { nil }
  func putBack(_ aside: String) {}
  func removeAnswer() {}
  func leave(_ answer: WidgetAnswer) {}
  func runningTimers() -> [String] { Array(timers) }
  func start(_ timer: LockTimer) -> Bool {
    timers.insert(timer.name)
    return true
  }
  func stop(_ names: [String]) { timers.subtract(names) }
  func liftOld() -> Bool { false }
  func isOldShut() -> Bool { false }
  func set(_ apps: [AppChoice]) { shut = apps }
  func isShut() -> Bool { !shut.isEmpty }
  func reading(for book: LockBook) -> LockReading {
    LockReading(
      access: .allowed, appsReadable: true, daytimeAppsGone: [], choicesAreVoid: false,
      places: [:], ticks: nil, phone: "this phone")
  }
}

/// What the app holds: the real lock, with six apps chosen and no times yet.
// Unchecked because every use of the phone is inside the mutex.
final class RealLock: LockPart, @unchecked Sendable {
  private let phone = Mutex(PlainPhone())
  private let calendar: Calendar

  init(_ calendar: Calendar, at now: Date) {
    self.calendar = calendar
    phone.withLock { phone in
      let run = LockRun(phone, in: calendar)
      _ = run.begin(with: LockStart(usual: nil, apps: AppChoice()), id: UUID(), at: now)
      _ = run.wake(.app, .choose(AppChoice(data: Data([1]), count: 6)), id: UUID(), at: now)
    }
  }

  private let pretended = Mutex<LockState?>(nil)
  func pretend(_ state: LockState?) { pretended.withLock { $0 = state } }

  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    .refused(.readOnly, status(at: now))
  }
  func status(at now: Date) -> LockStatus {
    let real = phone.withLock { LockRun($0, in: calendar).status(at: now) }
    guard let state = pretended.withLock({ $0 }) else { return real }
    return LockStatus(state, span: real.span, apps: 6, unlocksLeft: 3, version: 1)
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    phone.withLock { LockRun($0, in: calendar).would(command, id: UUID(), at: now) }
  }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    let answer = phone.withLock {
      LockRun($0, in: calendar).wake(.app, command, id: UUID(), at: now)?.answer
    }
    return answer ?? .refused(.readOnly, status(at: now))
  }
  func nights() -> [NightRecord] { phone.withLock { $0.book?.nights ?? [] } }
  func usual() -> UsualHours? { phone.withLock { $0.book?.usual } }
  func rules() -> NightRules { phone.withLock { $0.book?.rules ?? .init() } }
  func daytime() -> [DaytimeLock] { [] }
  func places() -> [SavedPlace] { [] }
}
