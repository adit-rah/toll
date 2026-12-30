import Alarm
import Foundation
import Promises
import Words

extension Mornings {
  // MARK: - Which time

  static func choose(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let time = base(state, now)
    let times = WakeTimes(now)
    var chosen: Set<String> = []
    if state.other == nil, let weekdays = times?.weekdays, let weekends = times?.weekends {
      if weekends == weekdays { chosen = ["same"] }
      if weekends == extra(time, state) { chosen = ["hour"] }
    }
    return Page(
      id, .above, wayOut: .back, title: words.whenToWake,
      parts: trouble(now) + [
        .choices(
          id: "wake",
          [
            Choice("same", words.everyDay(time)),
            Choice(
              "hour", words.laterOnWeekends(time, extra(time, state)), detail: words.anExtraHour),
            Choice("other", words.anotherTime),
            Choice("none", words.noAlarm),
          ], chosen: chosen, many: false)
      ])
  }

  /// An alarm someone counts on and iPhone doesn't hold comes before anything else.
  private static func trouble(_ now: Snapshot) -> [Part] {
    guard case .setYourOwn(let ring, let why) = now.nextAlarm else { return [] }
    let title = words.setYourOwn(now.clock(ring))
    return [.card(Card(title: title, detail: words.reason(why), opens: "how-it-stands"))]
  }

  /// What the choices are built on: the wheel, the plan's offer, their alarm, then when apps unlock.
  static func base(_ state: State, _ now: Snapshot) -> TimeOfDay {
    state.other ?? state.offer?.steady?.wake ?? WakeTimes(now)?.weekdays ?? weekday(now)
  }

  private static func weekday(_ now: Snapshot) -> TimeOfDay {
    now.usual?.byWeekday[2]?.unlock ?? now.facts.value(.awake, at: now.now) ?? TimeOfDay(7)
  }

  private static func extra(_ time: TimeOfDay, _ state: State) -> TimeOfDay {
    if let steady = state.offer?.steady, steady.wake == time { return steady.weekend }
    return time.adding(Numbers.extraMinutes)
  }

  static func chose(_ choice: String, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    let time = base(state, now)
    switch choice {
    case "same": return wish(.everyDay(time), &state, now)
    case "hour": return wish(.extraHour(time, weekend: extra(time, state)), &state, now)
    case "other": return [.go(.anotherTime)]
    default:
      return [.send(.plan(.remove(.alarm)))] + sent(.weekends(nil)) + usualUnlock(now)
        + answer(false, state.offer, now) + [.close]
    }
  }

  // MARK: - Friday evening

  /// Only of someone with an alarm: there's nothing to change for anyone else.
  static func asksAboutSaturday(_ now: Snapshot) -> Bool {
    now.calendar.component(.weekday, from: now.now) == 6 && WakeTimes(now)?.weekends != nil
  }

  /// The night that starts this evening, also when it's still morning.
  private static func tonight(_ now: Snapshot) -> Night {
    let isMorning = now.calendar.component(.hour, from: now.now) < 12
    return now.night.adding(isMorning ? 1 : 0, in: now.calendar)
  }

  private static func saturdayTimes(_ now: Snapshot) -> (usual: TimeOfDay, today: TimeOfDay) {
    let times = WakeTimes(now)
    let before = tonight(now).adding(-1, in: now.calendar)
    let today = times?.time(after: before) ?? times?.weekdays ?? weekday(now)
    return (times?.weekends ?? today.adding(Numbers.extraMinutes), today)
  }

  static func saturday(_ now: Snapshot) -> Page {
    let (usual, today) = saturdayTimes(now)
    // The page says the alarm can wait, so there's always a later time to choose.
    let later = Phrase(Format.time(usual.adding(Numbers.extraMinutes)))
    let first = usual == today ? [Choice("hour", later, detail: words.anExtraHour)] : []
    return Page(
      .saturday, .above, wayOut: .close, title: words.whatTimeTomorrow, lead: words.itsSaturday,
      parts: [
        .choices(
          id: "saturday",
          first + [Choice("usual", Phrase(Format.time(usual)), detail: words.usualWeekend)]
            + (usual == today
              ? [] : [Choice("today", Phrase(Format.time(today)), detail: words.sameAsToday)])
            + [Choice("none", words.noAlarm)],
          chosen: [], many: false)
      ])
  }

  static func choseSaturday(_ choice: String, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    let (usual, today) = saturdayTimes(now)
    let night = tonight(now)
    switch choice {
    case "usual": return once(night, usual, now) + [.close]
    case "today": return wish(.once(night, today), &state, now)
    case "hour":
      return wish(.once(night, usual.adding(Numbers.extraMinutes)), &state, now)
    default: return once(night, nil, now) + [.close]
    }
  }
}
