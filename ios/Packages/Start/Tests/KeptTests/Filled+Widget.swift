import Foundation

@testable import Promises

extension Made {
  static let widgetDay = WidgetDay(
    form: WidgetDay.form, from: date, until: later, zone: "Asia/Kolkata",
    days: [.init(night: night, lines: [.init(line: .freeTime, at: date, ends: later)])],
    lateEvent: .init(offer: id(1), lock: date, ends: later), wentOutside: night, usual: usual,
    window: .openSea,
    sky: SkyPlace(
      city: "Pune", latitude: 18.5, longitude: 73.9, timeZone: "Asia/Kolkata", snowyWinters: true,
      corrected: true))

  /// Built field by field, so that even a name the lock would leave out has to come back.
  static let widgetAnswer = WidgetAnswer(
    form: WidgetAnswer.form,
    status: LockStatus(
      .locked(.init(since: date, early: true, undoUntil: later, morning: true, locksAgain: later)),
      span: span, apps: 4, unlocksLeft: 2, version: 7, tonight: .byHand,
      daytime: [DaytimeOn(id: id(1), name: "Work", until: later)], waiting: .newTimes,
      hasNoTimerToLock: true),
    from: date, trueUntil: later, zone: "Asia/Kolkata")
}
