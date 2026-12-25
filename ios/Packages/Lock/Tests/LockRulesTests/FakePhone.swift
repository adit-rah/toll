import Foundation
import Promises

@testable import LockRules

/// An iPhone that behaves as Apple describes it: a timer is only heard while the phone is in use, a
/// start comes at the first use inside its hours, and it takes 20 at most. It can also misbehave on
/// request: refuse a timer, lose a call, or stop the program between any two steps.
final class FakePhone: LockPhone {
  struct Set {
    var timer: LockTimer
    var since: Date
    var began: Date?
    var looked: Date?
  }
  enum Saved { case nothing, book, newer, unreadable, nowhere }

  var calendar: Calendar
  var now = Date.distantPast
  var data: Data?
  var saved = Saved.nothing
  var spare: LockSpare?
  var hadOne = false
  var timers: [String: Set] = [:]
  var shield = LockBook.Shield.open
  var access = Access.allowed
  var appsReadable = true
  var places: [UUID: Bool] = [:]
  var ticks: Ticks?
  var id = "this phone"
  var mark = false

  var refuses: (LockTimer) -> Bool = { _ in false }
  var most = 0
  var refusedForRoom = 0
  var canWrite = true
  /// The program is stopped after this many more steps.
  var steps: Int?
  var log: [String] = []

  init(_ calendar: Calendar) { self.calendar = calendar }

  private func isAlive() -> Bool {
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
    case .book, .newer:
      let lost = LockBook.Lost()
      let decoder = JSONDecoder()
      if let key = LockBook.lost { decoder.userInfo[key] = lost }
      guard let data, let book = try? decoder.decode(LockBook.self, from: data) else {
        return .unreadable(spare)
      }
      return saved == .newer ? .newer(book) : .book(book, lost: lost.parts)
    }
  }

  func write(_ book: LockBook, spare: LockSpare) -> Bool {
    guard isAlive(), canWrite, let data = try? JSONEncoder().encode(book) else { return false }
    self.data = data
    self.spare = spare
    saved = .book
    return true
  }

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

  func set(_ shield: LockBook.Shield, _ apps: AppChoice) {
    guard isAlive(), shield != .leave else { return }
    self.shield = shield
  }
  func isShut() -> Bool { shield == .shut }

  func reading(for book: LockBook) -> LockReading {
    LockReading(
      access: access, appsReadable: appsReadable, places: places, ticks: ticks, phone: id)
  }

  /// What iPhone would call the lock for, with the phone in use at `now`.
  func calls(at now: Date) -> [LockWake] {
    var calls: [LockWake] = []
    for (name, one) in timers.sorted(by: { $0.key < $1.key }) {
      if let began = one.timer.began(at: now, in: calendar) {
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
