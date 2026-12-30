import Foundation
import Pages
import Promises

@testable import LockRules

extension Made {
  static var lockBook: LockBook {
    var book = LockBook()
    book.usual = usual
    book.rules = rules
    book.apps = apps
    book.daytime = [daytime]
    book.daytimeApps = [AppsOf(id: id(1), apps: apps)]
    book.deletedApps = DeletedApps(id: id(6), apps: apps, until: later)
    book.places = [
      SavedPlace(id: id(2), name: "Home", latitude: 1.5, longitude: 2.5, meters: 80, isHome: true)
    ]
    book.tonight = .init(
      night: night, span: span, why: .turnIn(with: id(3)), from: .siri, at: date,
      before: .init(span: span, why: .turnIn(with: id(4)), at: later), undoUntil: later,
      hoursOver: span)
    book.pause = Pause(why: .ill, from: date, until: later, at: date, isSettingUp: true)
    book.unlock = Unlock(
      id: id(5), kind: .urgent, opens: date, locksAgain: later, isOpen: true, isCounted: true,
      hasNoTimer: true, endsEarlyLock: true, from: "one")
    book.skippedToday = [SkippedToday(id: id(1), until: date, isAsked: true)]
    book.night = NightOn(
      night: night, span: span, since: date, from: .focus, early: true, undoUntil: later,
      isAway: true, ahead: 7200)
    book.daytimeOn = [DaytimeLockOn(id: id(1), span: span, isAway: true, ahead: 7200)]
    book.later = [.saveDaytime(daytime)]
    book.laterApps = [AppsOf(id: id(1), apps: apps)]
    book.counted = [date]
    book.countedByDay = [later]
    book.ended = Ended(night: night, at: date)
    book.past.ended = [Ended(night: night, at: later)]
    book.past.choices = [
      .init(
        night: night, span: span, why: .turnIn(with: id(3)), from: .siri, at: later,
        before: .init(span: span, why: .turnIn(with: id(4)), at: date), undoUntil: date,
        hoursOver: span)
    ]
    book.past.pauses = [
      Pause(why: .ill, from: later, until: date, at: later, isSettingUp: true)
    ]
    book.setUpAt = date
    book.freeUntil = later
    book.pauseEnded = date
    book.wayOuts = [later]
    book.access = .allowed
    book.appsReadable = false
    book.daytimeAppsGone = [id(1)]
    book.appsVoid = true
    book.daytimeAppsVoid = [id(1)]
    book.seen = [PlaceSeen(id: id(2), isInside: true, at: date)]
    book.clock = ClockAnchor(at: date, ticks: Ticks(boot: "one", seconds: 90.5), ahead: 3600)
    book.zone = "Europe/Paris"
    book.said = [ClockSaid(at: date, seconds: 3600)]
    book.note = nightNote
    book.nights = [record]
    book.recorded = night
    book.timers = TimerBook(
      running: [
        .init(
          timer: LockTimer(name: "night.1", hours: .daily(from: time, to: morning), secondLook: 5),
          since: date, heard: later)
      ], refused: ["day.1"], doubts: ["check.1": date], isUnsure: true)
    book.wayOuts = [later]
    book.faults = [LockFault(kind: .clockMoved, at: date, detail: "60")]
    book.asides = [2: date]
    book.phone = "a phone"
    return book
  }

  private static var nightNote: NightNote {
    NightNote(
      night: night, planned: span, lockedAt: date, start: .late(minutes: 12), from: .widget,
      unlocks: 2, urgent: 1, unlockedAt: [later], firstUse: date, blocked: true, whyNotDue: .away,
      end: .late(minutes: 3), asked: .init(mark: "one", at: date), askedFrom: ["one": 2])
  }
}

extension Made {
  static var lockSpare: LockSpare {
    var spare = LockSpare(until: date)
    spare.wayOut = "wayout.1800000300.8.1.0.0-8.15.0.0.-300"
    return spare
  }
}
