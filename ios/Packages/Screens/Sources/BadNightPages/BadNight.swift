import Alarm
import Foundation
import Pages
import Promises
import SafetyCheck
import Words

/// The day after a bad night. It gets easier and never stricter: nothing locks earlier, and nobody is
/// told how they slept. The line about driving is on every page, and only leaving the page closes it.
public enum BadNight: Feature {
  public static let pages: [PageID] = [.howSlept, .planForToday, .nap, .sleepyByDay]

  public struct State: Sendable, Equatable {
    /// They said "Badly" just now.
    var badly = false
    /// When the nap they just started ends, until iPhone says it holds the alarm.
    var napEnds: Date?
    var isAsking = false
  }

  static var words: BadNightWords { BadNightWords(name: .current) }
  static var shared: SharedWords { words.shared }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    if now.lock.isNight { return atNight(id, state, now) }
    return switch id {
    case .howSlept: howSlept(state, now)
    case .nap: napPage(state, now)
    case .sleepyByDay: sleepyByDay(state, now)
    default: planForToday(id, now)
    }
  }

  // MARK: - The line about driving

  static func needsWarning(_ state: State, _ now: Snapshot) -> Bool {
    let slept = now.facts.value(.lastNightMinutes, at: now.now)
    return state.badly || slept.map { $0 < Numbers.shortNightMinutes } == true
      // Said without a number to those whose sleep times stay hidden.
      || now.situation.contains(.veryShortNight)
      || now.own[.roughDay]?.isOn(now) == true
      || now.facts.value(.fallsAsleepInDay, at: now.now) == true
  }

  private static func warning(_ state: State, _ now: Snapshot) -> [Part] {
    needsWarning(state, now) ? [.warning(SafetyCheck.drivingWarning)] : []
  }

  /// With what's said under the title. The line about driving comes before it, so that at the largest
  /// text it's still on the screen.
  private static func said(
    _ lead: Phrase?, _ id: PageID, wayOut: Page.WayOut? = nil, title: Phrase, _ state: State,
    _ now: Snapshot, main: PageButton, others: [PageButton] = []
  ) -> Page {
    let warning = warning(state, now)
    return Page(
      id, .view, wayOut: wayOut, title: title, lead: warning.isEmpty ? lead : nil,
      parts: warning.isEmpty ? [] : warning + (lead.map { [.words($0)] } ?? []),
      main: main, others: others)
  }

  /// The night they last got up from. It's the same one until they've slept again, also past midnight.
  static func lastNight(_ now: Snapshot) -> Night {
    if let up = lastUp(now) { return up.night }
    let isMorning = now.calendar.component(.hour, from: now.now) < 12
    return now.night.adding(isMorning ? 0 : -1, in: now.calendar)
  }

  /// A page left open while the lock comes asks nothing more.
  private static func atNight(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let until = now.lock.isLocked ? now.lock.span?.unlock : nil
    return said(
      until == nil ? nil : shared.callsStillWork, id, wayOut: .close,
      title: until.map { shared.appsLockedUntil(now.clock($0)) } ?? shared.tonight, state, now,
      main: PageButton("done", shared.ok, .main))
  }

  // MARK: - How did you sleep?

  private static func howSlept(_ state: State, _ now: Snapshot) -> Page {
    Page(
      .howSlept, .view, title: words.howDidYouSleep,
      parts: warning(state, now) + [
        .pair(PageButton("well", words.well, .quiet), PageButton("badly", words.badly, .quiet))
      ],
      others: [PageButton("skip", words.skip)])
  }

  private static func sleepyByDay(_ state: State, _ now: Snapshot) -> Page {
    Page(
      .sleepyByDay, .view, wayOut: .close, title: words.howOftenSleepy,
      parts: warning(state, now) + [
        .choices(
          id: "sleepy",
          [
            Choice("rarely", words.rarely), Choice("some", words.someDays),
            Choice("most", words.mostDays),
          ], chosen: [], many: false)
      ])
  }

  // MARK: - The nap

  private static func napPage(_ state: State, _ now: Snapshot) -> Page {
    if let alarm = now.napAlarm {
      if case .on(let ring) = alarm {
        let stop = PageButton("stop", words.stopAlarm)
        return napping(words.willRing(now.clock(ring)), stop, state, now)
      }
      if case .setYourOwn(let ring, _) = alarm {
        return napping(words.alarm.setYourOwn(now.clock(ring)), nil, state, now)
      }
    }
    // Started here, and nothing shows it arrived.
    if let ends = state.napEnds, ends > now.now {
      return napping(words.alarm.setYourOwn(now.clock(ends)), nil, state, now)
    }
    guard mayNap(now, at: now.now) else { return planForToday(.nap, now) }
    let ends = now.clock(AlarmChoices.napEnds(Numbers.napMinutes, from: now.now))
    let refused = now.allowed[.alarms] == false
    return said(
      refused ? words.setYourOwnAndWait(ends) : words.willRingAndWait(ends), .nap,
      title: words.takeANap, state, now,
      main: refused
        ? PageButton("done", shared.ok, .main) : PageButton("start", words.startAlarm, .main),
      others: [PageButton("skip-nap", words.skipIt)])
  }

  /// There's something to stop only when iPhone holds it.
  private static func napping(
    _ title: Phrase, _ stop: PageButton?, _ state: State, _ now: Snapshot
  ) -> Page {
    said(
      words.waitUntilAwake, .nap, title: title, state, now,
      main: PageButton("done", shared.ok, .main),
      others: stop.map { [$0] } ?? [])
  }

  // MARK: - What a tap does

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if now.lock.isNight {
      return input == .leftAlone ? [.fade] : input == .tap("done") ? [.close] : []
    }
    switch input {
    case .tap("well"):
      let isOver = now.own[.roughDay]?.isEnded(byWell: now) ?? false
      return (isOver ? RoughDay.over() : []) + [
        .send(.answer(message: PageID.howSlept.rawValue, .yes)), .close,
      ]
    case .tap("skip"): return [.send(.answer(message: PageID.howSlept.rawValue, .notNow)), .close]
    case .tap("badly"):
      state.badly = true
      return RoughDay(night: lastNight(now), onHomeScreen: false, said: now.now).sent()
        + [.send(.answer(message: PageID.howSlept.rawValue, .yes)), .go(.planForToday)]
    case .tap("transit"):
      return URL(string: "https://maps.apple.com/?dirflg=r").map { [.openLink($0)] } ?? []
    case .tap("home-screen"):
      // Still the same bad night, so it ends when it would have.
      let same = now.own[.roughDay].flatMap { $0.isOn(now) ? $0 : nil }
      return RoughDay(
        night: same?.night ?? lastNight(now), onHomeScreen: true, said: same?.said ?? now.now
      ).sent()
        // With nothing to show it on yet, they're shown how to add one.
        + [now.allowed[.widgetGallery] == true ? .close : .go(.widgetSteps)]
    case .tap("no-thanks"), .tap("skip-nap"), .tap("done"):
      return [.close]
    case .tap("nap"): return [.go(.nap)]
    case .tap("start"): return startNap(&state, now)
    case .answered(.alarms, let yes): return answered(yes, &state, now)
    case .tap("stop"):
      state.napEnds = nil
      return [.send(.evening(.endNap)), .close]
    case .choose("sleepy", let often): return sleepy(often, now)
    default: return []
    }
  }

  /// The plan asks how they are before it asks whether it's helping. "Most days" never goes on to
  /// that: it's crossed off, and they're asked about their nights instead.
  private static func sleepy(_ often: String, _ now: Snapshot) -> [PageStep] {
    let kept = now.facts.value(.planAsks, at: now.now)?.contains(.keptEightWeeks) == true
    let said = PageStep.send(.answer(message: PageID.sleepyByDay.rawValue, .yes))
    if often == "most" {
      let never = PageStep.send(.answer(message: PageID.askAfterEightWeeks.rawValue, .yes))
      return (kept ? [never] : []) + [.go(.healthSigns)]
    }
    return [said, kept ? .go(.askAfterEightWeeks) : .close]
  }

  private static func startNap(_ state: inout State, _ now: Snapshot) -> [PageStep] {
    if now.allowed[.alarms] == nil {
      state.isAsking = true
      return [.ask(.alarms)]
    }
    state.napEnds = AlarmChoices.napEnds(Numbers.napMinutes, from: now.now)
    return [.send(.evening(.nap(minutes: Numbers.napMinutes)))]
  }

  /// After a no the page gives the time to set their own for.
  private static func answered(_ yes: Bool, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    guard state.isAsking else { return [] }
    state.isAsking = false
    state.napEnds = AlarmChoices.napEnds(Numbers.napMinutes, from: now.now)
    return yes ? [.send(.evening(.nap(minutes: Numbers.napMinutes)))] : []
  }
}

extension Snapshot {
  func clock(_ date: Date) -> TimeOfDay {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
  }
}
