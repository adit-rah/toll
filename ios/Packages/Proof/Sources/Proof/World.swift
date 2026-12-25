import Foundation
import Promises
import StandIns

/// Something the world does to a phone or its owner does on it.
enum Act: Sendable {
  case phone(PhoneEvent)
  case tap(Tap)
  /// Two buttons at the same instant, from two places.
  case twoTaps(Tap, Tap)
  case batteryDies(hours: Int)
  case look
}

/// A button, before the times it needs are known: they come from the lock at the moment of the tap.
enum Tap: Sendable, CaseIterable {
  case lockNow, undo, lockLater, turnIn, earlyStart, skip, useUsual, urgent, fiveMinutes
  case keepLocked, lockAgain, imUp, pause, resume, setUsual

  func command(_ span: Span?, _ now: Date, _ dice: inout Dice) -> LockCommand? {
    // Asked at any time, as a real phone may be; what can't be done, the lock refuses.
    switch self {
    case .lockNow: .lockNow(from: .app)
    case .undo: .undo(from: .app)
    case .lockLater:
      span.map { .lockLater($0.lock.addingTimeInterval(Double(15 + dice.roll(120)) * 60)) }
    case .turnIn:
      span.map {
        .turnIn(
          $0.lock.addingTimeInterval(Double(-dice.roll(60)) * 60), with: Circles.friendID(1))
      }
    case .earlyStart:
      span.map {
        // Mostly a little before the next lock, or one up to 2 days after it. Sometimes any hours
        // at all, as a late event or a turned-round day would ask for.
        if dice.chance(300) {
          let from = now.addingTimeInterval(Double(1 + dice.roll(60)) * 3600)
          return .tonight(
            Span(lock: from, unlock: from.addingTimeInterval(Double(1 + dice.roll(14)) * 3600)))
        }
        let after = Double(dice.roll(3)) * 86_400
        return .tonight(
          Span(
            lock: $0.lock.addingTimeInterval(after - 900),
            unlock: $0.unlock.addingTimeInterval(after - 1800)))
      }
    case .skip: .skipTonight
    case .useUsual: .useUsualTonight
    case .urgent: .unlock(.urgent)
    case .fiveMinutes: .unlock(.fiveMinutes)
    case .keepLocked: .keepLocked
    case .lockAgain: .lockAgain
    case .imUp: .imUp
    case .pause:
      // Some end within the night, some days on, some only when it's turned back on.
      .pause(
        dice.pick([.chosen, .ill, .away]),
        until: dice.chance(150) ? nil : now.addingTimeInterval(Double(1 + dice.roll(72)) * 3600))
    case .resume: .resume
    case .setUsual: .setUsual(.init(every: Tap.hours(&dice)))
    }
  }

  /// Mostly an evening and a morning. Sometimes a day sleeper's, at any time of the clock.
  private static func hours(_ dice: inout Dice) -> UsualHours.Hours {
    guard dice.chance(300) else {
      return .init(
        lock: .init(minutes: 21 * 60 + 10 * dice.roll(36)),
        unlock: .init(minutes: 6 * 60 + 10 * dice.roll(24)))
    }
    let lock = TimeOfDay(minutes: 10 * dice.roll(144))
    return .init(lock: lock, unlock: lock.adding(240 + 10 * dice.roll(48)))
  }
}

struct Happening: Sendable {
  let at: Date
  let act: Act
}

/// One day of a life, from noon to the next noon, by the clock of wherever the phone is.
func day(_ night: Night, _ person: Person, _ calendar: Calendar, _ dice: inout Dice) -> [Happening]
{
  var day: [Happening] = []
  func moment(_ time: TimeOfDay, _ shift: Int = 0) -> Date {
    (night.date(at: time, in: calendar) ?? .distantPast).addingTimeInterval(Double(shift) * 60)
  }
  func add(_ date: Date, _ act: Act) { day.append(Happening(at: date, act: act)) }
  func late() -> Int { dice.chance(Numbers.lateWake) ? 15 + dice.roll(200) : dice.roll(4) }

  let later = night.isWeekend(in: calendar) ? person.weekendLater : 0
  let lock = person.asleep.adding(-30 + later).rounded(to: 10)
  let unlock = person.awake.adding(later)

  add(moment(.init(12, 30)), .look)
  add(moment(.init(17), dice.roll(120)), .phone(.opened))
  add(moment(lock, -30 - dice.roll(90)), .phone(.opened))
  if dice.chance(400) {
    add(
      moment(lock, -40 + dice.roll(30)),
      .tap(dice.pick([.lockNow, .lockLater, .turnIn, .earlyStart, .skip, .pause, .setUsual])))
  }
  if dice.chance(120) {
    add(moment(lock, -9), .tap(.lockNow))
    add(moment(lock, -9).addingTimeInterval(5), .tap(dice.pick([.undo, .lockAgain])))
  }
  if dice.chance(150) { add(moment(lock, -5), .tap(dice.pick([.useUsual, .resume]))) }
  if dice.chance(Numbers.twoTaps) {
    add(moment(lock, -3), .twoTaps(dice.pick(Tap.allCases), dice.pick(Tap.allCases)))
  }
  add(moment(lock, -1), .look)
  add(moment(lock, late()), .phone(.woke))

  // Up in the night, sometimes more than once.
  let asleep = max(1, lock.minutes(to: unlock) + (lock.minutes(to: unlock) < 0 ? 1440 : 0))
  for _ in 0..<dice.roll(4) {
    let up = moment(lock, 1 + dice.roll(asleep))
    add(up, .phone(.opened))
    let first: Tap = dice.pick([.urgent, .fiveMinutes, .fiveMinutes, .imUp, .skip, .pause])
    if dice.chance(Numbers.twoTaps) {
      add(up.addingTimeInterval(20), .twoTaps(first, dice.pick(Tap.allCases)))
    } else {
      add(up.addingTimeInterval(20), .tap(first))
    }
    if dice.chance(400) {
      add(up.addingTimeInterval(90), .tap(dice.pick([.lockAgain, .keepLocked, .resume, .pause])))
    }
    // A change of mind, later in the same night.
    if dice.chance(300) {
      add(
        up.addingTimeInterval(Double(5 + dice.roll(90)) * 60), .tap(dice.pick([.pause, .resume])))
    }
  }

  add(moment(unlock, -20), .look)
  add(moment(unlock, late()), .phone(.woke))
  add(moment(unlock, 10 + late()), .phone(.opened))
  return day
}
