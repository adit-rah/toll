import Alarm
import Foundation
import Pages
import Promises
import Words

extension Mornings {
  // MARK: - Whether it will ring

  static func standing(_ state: State, _ now: Snapshot) -> Page {
    let ok = PageButton("done", shared.ok, .main)
    let other = Part.rows([Row("choose", words.chooseWakeUp)])
    func page(
      _ title: Phrase, _ lead: Phrase?, _ main: PageButton, _ parts: [Part],
      _ others: [PageButton] = []
    ) -> Page {
      Page(
        .alarmSet, .view, wayOut: .close, title: title, lead: lead, parts: parts, main: main,
        others: others)
    }
    func setYourOwn(_ time: TimeOfDay, _ why: AlarmsHeld.Trouble) -> Page {
      let title = words.setYourOwn(time)
      let then = PageButton("done", shared.ok, .quiet)
      switch why {
      case .notAsked:
        let allow = PageButton("allow", shared.allow, .main)
        return page(title, words.reason(why), allow, [], [then])
      case .notAllowed:
        let settings = PageButton("settings", words.openSettings, .main)
        return page(title, words.reason(why), settings, [], [then])
      case .notSet: return page(title, refusal(state, now), ok, [other])
      }
    }
    // Whatever iPhone still holds, it isn't what they chose.
    if let wanted = state.wanted, !isTaken(wanted, now) {
      return setYourOwn(wanted.time, now.allowed[.alarms] == false ? .notAllowed : .notSet)
    }
    switch now.nextAlarm {
    case .on(let ring):
      let note: [Part] = staysBehind(ring, state, now) ? [.note(words.openThere)] : []
      return page(words.alarmOn, schedule(ring, now), ok, note + [other])
    case .setYourOwn(let ring, let why): return setYourOwn(now.clock(ring), why)
    case .noAlarm: return page(words.noAlarm, nil, ok, [other])
    // Nobody can say there's no alarm, or that there's one.
    case .unknown: return page(words.setYourOwn, nil, ok, [other])
    }
  }

  /// A changed morning more than a day ahead is set for a moment and not for an hour, so it doesn't
  /// follow them to another time zone until the app has looked again.
  private static func staysBehind(_ ring: Date, _ state: State, _ now: Snapshot) -> Bool {
    guard case .once? = state.wanted else { return false }
    return ring.timeIntervalSince(now.now) > 24 * 3600
  }

  private static func isTaken(_ wish: Wish, _ now: Snapshot) -> Bool {
    guard let times = WakeTimes(now) else { return false }
    return switch wish {
    case .everyDay(let time): times.weekdays == time && times.weekends == time
    case .extraHour(let time, let weekend): times.weekdays == time && times.weekends == weekend
    case .once(let night, let time): times.time(after: night) == time
    }
  }

  /// Nil until iPhone has listed its alarms since they chose: it hasn't refused one yet.
  private static func refusal(_ state: State, _ now: Snapshot) -> Phrase? {
    if let chosen = state.chosenAt {
      guard let asked = now.facts[.alarmsHeld]?.asOf, asked > chosen else { return nil }
    }
    return words.reason(.notSet)
  }

  /// Every week's times when they're true of every morning, else only the next one.
  private static func schedule(_ ring: Date, _ now: Snapshot) -> Phrase {
    switch now.alarmWeek {
    case .everyDay(let time)?: words.everyDay(time)
    case .weekends(let weekend, let time)?: words.laterOnWeekends(time, weekend)
    case nil: Phrase(Format.moment(ring, now: now.now, in: now.calendar).capitalizedFirst)
    }
  }

  // MARK: - Your mornings

  /// How much later weekends are. Nil unless it's known for this person and worth showing.
  static func later(_ now: Snapshot) -> Int? {
    guard let weekday = now.facts.value(.awake, at: now.now),
      let weekend = now.facts.value(.awakeWeekend, at: now.now)
    else { return nil }
    let minutes = weekday.minutes(to: weekend)
    return minutes > Numbers.laterMinutes ? minutes : nil
  }

  static func yourMornings(_ later: Int, _ now: Snapshot) -> Page {
    let wakeUps = now.facts.value(.recentWakeUps, at: now.now) ?? []
    let chart = dots(wakeUps, now).map { [Part.chart($0)] } ?? []
    return Page(
      .yourMornings, .view, wayOut: .close, title: words.later(later),
      // Right under the title it's the lead. Under the dots it's read after them.
      lead: chart.isEmpty ? words.thatsCommon : nil,
      parts: chart.isEmpty ? [] : chart + [.words(words.thatsCommon)],
      main: PageButton("choose", words.chooseWakeUp, .main),
      others: [PageButton("keep", words.keepIt, .quiet)])
  }

  private static func dots(_ mornings: [WakeUp], _ now: Snapshot) -> Chart? {
    let all = mornings.map(\.time.minutesAfterNoon)
    guard let first = all.min(), let last = all.max(),
      let weekday = now.facts.value(.awake, at: now.now),
      let weekend = now.facts.value(.awakeWeekend, at: now.now)
    else { return nil }
    let hours = Array((first + 30) / 60...(last + 30) / 60)
    let step = (hours.count + Numbers.mostChartLines - 1) / Numbers.mostChartLines
    let lines = hours.filter { ($0 - hours[0]) % step == 0 }.map { hour in
      Chart.Line(
        at: hour * 60, Phrase(Format.time(TimeOfDay(minutes: 720 + hour * 60), .short)))
    }
    return Chart(
      .dots,
      marks: mornings.map {
        Chart.Mark(
          nil, from: $0.time.minutesAfterNoon, second: $0.night.isWeekend(in: now.calendar))
      },
      lines: lines, spoken: words.spokenChart(weekday, weekend),
      series: [.init(words.weekdays), .init(words.weekends)])
  }
}
