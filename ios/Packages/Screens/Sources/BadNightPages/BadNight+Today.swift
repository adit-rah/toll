import Foundation
import Pages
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
      add(id, lastUp(now)?.wake.addingTimeInterval(Double(minutes) * 60), name, nil, topics)
    }
    func add(
      _ id: String, _ at: Date?, _ name: Phrase, _ detail: Phrase?, _ topics: Set<Message.Topic>,
      end: Row.End = .nothing(nil)
    ) {
      guard let at, at > now.now, may(topics, now) else { return }
      rows.append(
        Row(
          id, time: Phrase(Format.time(at, in: now.calendar)), name, detail: detail,
          end: end))
    }
    let curtains = now.facts.value(.opensCurtains, at: now.now) == true
    add("outside", Numbers.outside, curtains ? words.openTheCurtains : words.goOutside, [.reminder])
    add("task", Numbers.hardestTask, words.hardestTask, [.reminder])
    add("coffee", lastCoffee(now), words.lastCoffee, nil, [.reminder])
    if let wake = lastUp(now)?.wake, now.clock(wake).minutes < Numbers.napIfAwakeBy {
      let at = wake.addingTimeInterval(Double(Numbers.nap) * 60)
      if mayNap(now, at: at) {
        add("nap", at, words.napFor20, words.onlyIfYouWant, [.nap], end: .opens(nil))
      }
    }
    if let lock = usualLock(now) {
      add("lock", lock, words.lockAsUsual, words.whenSleepy, [.lockTime])
    }
    return rows
  }

  /// Offered only after the health question has a clear no, never to someone with trouble sleeping, and
  /// only in their own day.
  static func mayNap(_ now: Snapshot, at time: Date) -> Bool {
    now.facts.value(.healthAnswer, at: now.now)?.mayOfferEarlierNapOrTest == true
      && may([.nap], now) && napTimes(now)?.contains(time) == true
  }

  /// From when the night is over by their lock and by their sleep, whether it locked or not, until a nap
  /// would take sleep from the next one or run into its lock.
  private static func napTimes(_ now: Snapshot) -> ClosedRange<Date>? {
    guard let up = lastUp(now), let hours = now.usual else { return nil }
    let weekday = up.night.weekday(in: now.calendar)
    let following = up.night.adding(1, in: now.calendar).weekday(in: now.calendar)
    guard let lock = hours.nearest(to: following)?.lock else { return nil }
    let awake =
      (up.night.isWeekend(in: now.calendar) ? now.facts.value(.awakeWeekend, at: now.now) : nil)
      ?? now.facts.value(.awake, at: now.now)
    let risen = awake.flatMap { next($0, after: up.wake.addingTimeInterval(-12 * 3600), now) }
    let asleep = now.facts.value(.asleep, at: now.now) ?? hours.nearest(to: weekday)?.lock
    let first = max(up.wake, risen ?? up.wake)
    let locks = [next(lock, after: up.wake, now), now.lock.span?.lock]
      .compactMap { $0 }.filter { $0 > up.wake }
      .map { $0.addingTimeInterval(-Double(Numbers.napMinutes) * 60) }
    let latest = asleep.flatMap { next($0, after: up.wake, now) }?
      .addingTimeInterval(-Double(SafetyCheck.napBeforeSleepMinutes) * 60)
    guard let latest, let last = (locks + [latest]).min(), first <= last else { return nil }
    return first...last
  }

  private static func next(_ time: TimeOfDay, after date: Date, _ now: Snapshot) -> Date? {
    now.calendar.nextDate(
      after: date, matching: DateComponents(hour: time.hour, minute: time.minute),
      matchingPolicy: .nextTime)
  }

  /// The one safety check, so a page never says what the widget may not.
  private static func may(_ topics: Set<Message.Topic>, _ now: Snapshot) -> Bool {
    let message = Message(
      id: "plan-for-today", rank: .plan, title: words.planForToday,
      shows: DateInterval(start: now.now, duration: 60), topics: topics)
    return SafetyCheck().check(message, for: now.situation, at: now.now) != nil
  }

  /// The usual wake-up they last had, whatever hours they sleep, and the night before it. These pages
  /// are only for someone who's up, so in the later half of a night it's the one just ahead.
  static func lastUp(_ now: Snapshot) -> (night: Night, wake: Date)? {
    [-2, -1, 0].compactMap { offset -> (night: Night, wake: Date)? in
      let night = now.night.adding(offset, in: now.calendar)
      guard let hours = now.usual?.nearest(to: night.weekday(in: now.calendar)),
        let span = night.span(lock: hours.lock, unlock: hours.unlock, in: now.calendar)
      else { return nil }
      let middle = span.lock.addingTimeInterval(span.unlock.timeIntervalSince(span.lock) / 2)
      return middle <= now.now ? (night, span.unlock) : nil
    }.last
  }

  /// Earlier than on other days, and never later. Only for someone whose plan has a last coffee.
  private static func lastCoffee(_ now: Snapshot) -> Date? {
    guard let wake = lastUp(now)?.wake, let usual = now.plan?.line(.lastCoffee)?.time else {
      return nil
    }
    let today = wake.addingTimeInterval(Double(Numbers.lastCoffee) * 60)
    return [today, next(usual, after: wake, now)].compactMap { $0 }.min()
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
