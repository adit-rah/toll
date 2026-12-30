import Foundation
import Promises
import SafetyCheck

/// The open day and evening. The headline goes by the widget's rules, in the widget's order, and a
/// test walks a day to hold the two together.
extension Screen {
  static var drivingWarning: Phrase { SafetyCheck.drivingWarning }

  /// The widget's own safety check, so home never says what the widget may not.
  func approved(_ topics: Set<Message.Topic>, _ title: Phrase) -> Message? {
    var situation = now.situation
    if let slept, slept < Numbers.shortNightMinutes { situation.insert(.veryShortNight) }
    let message = Message(
      id: "home", rank: .morning, title: title,
      shows: DateInterval(start: now.now, duration: 60), topics: topics)
    return SafetyCheck().check(message, for: situation, at: now.now)?.message
  }

  var slept: Int? { now.facts.value(.lastNightMinutes, at: now.now) }

  /// The alarm if there is one, else when apps unlock.
  private var wake: Date? {
    now.morning(.alarm)?.at ?? now.morning(.unlock)?.at ?? usualUnlock(of: now.night)
  }

  func usualUnlock(of night: Night) -> Date? {
    now.hours(of: night).flatMap {
      night.span(lock: $0.lock, unlock: $0.unlock, in: now.calendar)?.unlock
    }
  }

  /// The last wake-up that has happened, whatever hour they sleep.
  private var lastWake: Date? {
    let night = now.night
    return [
      now.morning(.alarm)?.at, usualUnlock(of: night.adding(-1, in: now.calendar)),
      usualUnlock(of: night),
    ].compactMap { $0 }.filter { $0 <= now.now }.max()
  }

  private var isAfterWaking: Bool {
    let fallback = now.onDate(of: now.now, hour: Numbers.warningWithoutTimesHour)
    guard let wake = lastWake ?? fallback else { return false }
    let noon = now.onDate(of: wake, hour: 12) ?? wake
    let few = wake.addingTimeInterval(Numbers.warningHours * 3600)
    return wake <= now.now && now.now < max(noon, few)
  }

  var needsDrivingWarning: Bool {
    let short = slept.map { $0 < Numbers.shortNightMinutes } ?? false
    let sleepy = now.facts.value(.fallsAsleepInDay, at: now.now) == true
    return (short || sleepy) && isAfterWaking
  }

  mutating func day() {
    let headlined = morningHeadline()
    comingUp(without: headlined, arranged: false)
    // What asks for an answer comes before what only tells.
    fullWeek()
    question()
    arrangedParts(today: true)
    if headlined == .freeTime, freeTimeButtons() { return }
    daytimeAhead()
    guard now.lock.span != nil, now.mayLockNow else { return }
    let unlock = now.lockNowWould?.unlock ?? now.now
    offerLockNow(words.lockNowSpoken(now.clock(unlock)))
  }

  /// A daytime lock that comes before the night's is named, so it's no surprise.
  private mutating func daytimeAhead() {
    guard let next = now.lock.next, next.daytime != nil,
      next.starts.timeIntervalSince(now.now) < Numbers.soonSeconds
    else { return }
    parts.append(.note(words.locksAt(next.name, now.atWhen(next.starts))))
  }

  /// Says the next thing that matters, and returns the plan line it used up.
  private mutating func morningHeadline() -> PlanLineKind? {
    // A short night is said first, since it may not be safe to drive to wherever they're going.
    if let slept, slept < Numbers.shortNightMinutes, sleptHeadline() { return nil }
    let at = now.now
    if let outside = now.morning(.goOutside)?.at, let wake,
      wake <= at, at < outside.addingTimeInterval(Double(Numbers.goOutsideUntilMinutes) * 60),
      now.facts.value(.beenOutside, at: at) != true,
      approved([.reminder], words.goOutside) != nil
    {
      let dark = now.hour(of: wake) < Numbers.lightFromHour
      // Someone who can't get out has nothing to say they're outside with.
      if now.facts.value(.curtains, at: at) == true {
        headline(words.appsAreUnlocked, words.openTheCurtains, opens: true)
        return .goOutside
      }
      if dark {
        headline(words.goOutside, words.onceItsLight, words.appsAreUnlocked, opens: true)
      } else {
        headline(
          words.goOutsideBy, Phrase(now.clock(outside)), words.appsAreUnlocked, opens: true)
      }
      main = button("outside", words.imOutside)
      return .goOutside
    }
    if tickedOutside() { return .lastCoffee }
    if sleptHeadline() { return nil }
    if let free = now.freeTime, free.start <= at, at < free.end,
      approved([.reminder], words.freeTimeUntil) != nil
    {
      headline(words.freeTimeUntil, Phrase(now.clock(free.end)), lockLine, opens: true)
      return .freeTime
    }
    if let coffee = now.moment(.lastCoffee)?.at,
      let from = now.onDate(of: at, hour: Numbers.coffeeFromHour), from <= at, at < coffee,
      approved([.reminder], words.lastCoffeeBy) != nil
    {
      headline(words.lastCoffeeBy, Phrase(now.clock(coffee)), words.appsAreUnlocked, opens: true)
      return .lastCoffee
    }
    lockTime()
    return nil
  }

  /// Once they've been out, the morning's line says it's done and names the next, for as long as
  /// going out would have been asked of them.
  private mutating func tickedOutside() -> Bool {
    let at = now.now
    guard let wake, wake <= at, let outside = now.morning(.goOutside)?.at,
      at < outside.addingTimeInterval(Double(Numbers.goOutsideUntilMinutes) * 60),
      now.facts.value(.beenOutside, at: at) == true,
      let coffee = now.moment(.lastCoffee)?.at, at < coffee,
      approved([.reminder], words.nextCoffeeBy) != nil
    else { return false }
    headline(words.nextCoffeeBy, Phrase(now.clock(coffee)), words.outsideDone, opens: true)
    return true
  }

  private mutating func sleptHeadline() -> Bool {
    guard shows(.lastNight), let slept, let wake = lastWake, wake <= now.now else {
      return false
    }
    // A short night's number stays as long as its warning does.
    let short = slept < Numbers.shortNightMinutes
    let until = now.onDate(of: now.now, hour: Numbers.morningUntilHour)
    guard short ? isAfterWaking : until.map({ now.now < $0 }) == true else { return false }
    guard let message = approved([.sleepLength], words.youSlept),
      !short || message.detail != nil
    else { return false }
    let night = now.facts.value(.lastNight, at: now.now)
    headline(
      words.youSlept, words.slept(slept),
      night.map { words.span(now.clock($0.lock), now.clock($0.unlock)) }, opens: true)
    return true
  }

  private var lockLine: Phrase? {
    guard case .locks(let span?) = now.lock.outlook else { return nil }
    return words.appsLockAt(now.clock(span.lock))
  }

  mutating func lockTime(below: Phrase? = nil) {
    guard let span = now.lock.span else {
      headline(words.noTimes, words.nothingLocks, words.chooseWhen)
      main = button("times", words.setTimes)
      return
    }
    let night = Night(containing: span.lock, in: now.calendar)
    let unlock = now.clock(span.unlock)
    // In the morning the next lock is this evening's, which needs no day beside it.
    let ahead = Snapshot.tonightsNight(at: now.now, usual: now.usual, calendar: now.calendar)
    let until =
      night > ahead
      ? words.nextNight(now.day(span.lock), until: unlock) : words.until(unlock)
    headline(shared.appsLockAt, Phrase(now.clock(span.lock)), below ?? until, opens: true)
  }

  mutating func question() {
    guard !now.lock.isNight, let asked = now.facts.value(.homeQuestion, at: now.now) else {
      return
    }
    // A line that means nothing alone goes under the name they chose.
    let label = asked.id == "ask-stillIll" ? words.imIll : nil
    // The coffee card says its time's reason and is put away here. Every other is one line.
    let whole = asked.id == "coffee-card"
    let detail = whole ? asked.detail : nil
    parts.append(
      .card(Card(label: label, title: asked.title, detail: detail, opens: whole ? nil : "question"))
    )
    guard whole else { return }
    for (place, button) in asked.buttons.enumerated() {
      parts.append(.button(PageButton("card-\(place)", button.label, .outline)))
    }
  }
}

extension Home {
  static func cardButton(_ place: Int, _ now: Snapshot) -> [PageStep] {
    let buttons = now.facts.value(.homeQuestion, at: now.now)?.buttons ?? []
    guard buttons.indices.contains(place) else { return [] }
    if case .open(let page) = buttons[place].command { return [.go(page)] }
    return [.send(buttons[place].command)]
  }
}

extension FactKey where Value == Bool {
  fileprivate static var curtains: Self { .init("plan.opensCurtains") }
}
