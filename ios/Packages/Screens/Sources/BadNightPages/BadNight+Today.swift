import Foundation
import Promises
import SafetyCheck
import Words

extension BadNight {
  // MARK: - A plan for today

  static func planForToday(_ id: PageID, _ now: Snapshot) -> Page {
    let rows = today(now)
    let hasTimes = rows.contains { $0.id != "lock" }
    return Page(
      id, .list, title: words.planForToday,
      parts: [
        .warning(
          SafetyCheck.drivingWarning, detail: words.canBeDangerous,
          action: PageButton("transit", words.showTransit))
      ] + (rows.isEmpty ? [] : [.rows(rows)]),
      main: hasTimes
        ? PageButton("home-screen", words.showOnHomeScreen, .main)
        : PageButton("done", shared.ok, .main),
      others: hasTimes ? [PageButton("no-thanks", shared.noThanks)] : [])
  }

  /// What's still ahead today, counted from when they usually wake up. The lock keeps its time.
  static func today(_ now: Snapshot) -> [Row] {
    var rows: [Row] = []
    func add(_ id: String, _ minutes: Int, _ name: Phrase, _ topics: Set<Message.Topic>) {
      add(id, wake(now)?.addingTimeInterval(Double(minutes) * 60), name, nil, topics)
    }
    func add(
      _ id: String, _ at: Date?, _ name: Phrase, _ detail: Phrase?, _ topics: Set<Message.Topic>
    ) {
      guard let at, at > now.now, may(topics, now) else { return }
      rows.append(
        Row(
          id, time: Phrase(Format.time(at, in: now.calendar)), name, detail: detail,
          end: .nothing(nil)))
    }
    add("outside", Numbers.outside, words.goOutside, [.reminder])
    add("task", Numbers.hardestTask, words.hardestTask, [.reminder])
    add("coffee", lastCoffee(now), words.lastCoffee, nil, [.reminder])
    if mayNap(now), let wake = wake(now), now.clock(wake).minutes < Numbers.napIfAwakeBy {
      let at = wake.addingTimeInterval(Double(Numbers.nap) * 60)
      add("nap", at, words.napFor20, words.onlyIfYouWant, [.nap])
    }
    if let lock = usualLock(now) {
      add("lock", lock, words.lockAsUsual, words.whenSleepy, [.lockTime])
    }
    return rows
  }

  /// Offered only after the health question has a clear no, and never to someone with trouble
  /// sleeping.
  static func mayNap(_ now: Snapshot) -> Bool {
    now.facts.value(.healthAnswer, at: now.now)?.mayOfferEarlierNapOrTest == true
      && may([.nap], now)
  }

  /// The one safety check, so a page never says what the widget may not.
  private static func may(_ topics: Set<Message.Topic>, _ now: Snapshot) -> Bool {
    let message = Message(
      id: "plan-for-today", rank: .plan, title: words.planForToday,
      shows: DateInterval(start: now.now, duration: 60), topics: topics)
    return SafetyCheck().check(message, for: now.situation, at: now.now) != nil
  }

  /// The last usual wake-up that has happened, whatever hours they sleep.
  private static func wake(_ now: Snapshot) -> Date? {
    [-1, 0].compactMap { offset -> Date? in
      let night = now.night.adding(offset, in: now.calendar)
      return now.usual?.byWeekday[night.weekday(in: now.calendar)].flatMap {
        night.span(lock: $0.lock, unlock: $0.unlock, in: now.calendar)?.unlock
      }
    }.filter { $0 <= now.now }.max()
  }

  /// Earlier than on other days, and never later. Only for someone whose plan has a last coffee.
  private static func lastCoffee(_ now: Snapshot) -> Date? {
    guard let wake = wake(now), let usual = now.plan?.line(.lastCoffee)?.time else { return nil }
    let today = wake.addingTimeInterval(Double(Numbers.lastCoffee) * 60)
    let night = Night(containing: wake, in: now.calendar).adding(1, in: now.calendar)
    return [today, night.date(at: usual, in: now.calendar)].compactMap { $0 }.min()
  }

  /// Nil when tonight's lock isn't the usual one, or there's none, so nothing untrue is said.
  private static func usualLock(_ now: Snapshot) -> Date? {
    guard now.lock.state == .open, let span = now.lock.span, now.lock.tonight == nil else {
      return nil
    }
    let night = Night(containing: span.lock, in: now.calendar)
    let hours = now.usual?.byWeekday[night.weekday(in: now.calendar)]
    let isUsual = hours?.lock == now.clock(span.lock)
    return isUsual && span.lock.timeIntervalSince(now.now) < 24 * 3600 ? span.lock : nil
  }
}
