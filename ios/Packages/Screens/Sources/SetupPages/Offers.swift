import Pages
import Promises
import Words

/// What the app may do for someone, offered once. They tap, and iPhone asks.
enum Offer: String, CaseIterable, Sendable {
  case reminder, alarm, earlyMornings, lastNight

  var question: SystemQuestion {
    switch self {
    case .reminder: .notifications
    case .alarm: .alarms
    case .earlyMornings: .calendar
    case .lastNight: .health
    }
  }
  /// What the plan has once it's on.
  var line: PlanLineKind? {
    switch self {
    case .reminder: .reminder
    case .alarm: .alarm
    case .earlyMornings, .lastNight: nil
    }
  }
}

extension Setup {
  // MARK: - Which ones

  /// Nothing about sleep for whoever leaves theirs alone, and nothing that hangs on a time nobody knows.
  private static func suits(_ offer: Offer, _ state: State, _ now: Snapshot) -> Bool {
    let locks = canLock(now) && !isOff(now)
    return switch offer {
    case .reminder: locks
    case .alarm: !state.choosesLock
    case .earlyMornings: !state.choosesLock && locks
    // Whoever let Apple Health fill their times in has it already.
    case .lastNight: !state.leavesSleepAlone
    }
  }

  /// On already, or refused before they came here, it isn't offered. What was tapped here stays where
  /// it is and says how that went.
  static func offered(_ state: State, _ now: Snapshot) -> [Offer] {
    guard hears(now), !state.isAgain else { return [] }
    return Offer.allCases.filter { offer in
      if state.tapped.contains(offer) { return true }
      return suits(offer, state, now) && now.allowed[offer.question] != false
        && !isOn(offer, state, now)
    }
  }

  static func hasOffers(_ state: State, _ now: Snapshot) -> Bool { !offered(state, now).isEmpty }

  /// "On" is said of what iPhone allows and the plan has, or has just been told.
  static func isOn(_ offer: Offer, _ state: State, _ now: Snapshot) -> Bool {
    guard now.allowed[offer.question] == true else { return false }
    guard let line = offer.line else { return true }
    if offer == .alarm, didNotSet(now) { return false }
    return now.plan?.line(line) != nil || state.taken.contains(offer) && !wasRemoved(line, now)
  }

  private static func wasRemoved(_ line: PlanLineKind, _ now: Snapshot) -> Bool {
    now.plan?.leftOut.contains { $0.kind == line && $0.why == .theyRemovedIt } ?? false
  }

  private static func didNotSet(_ now: Snapshot) -> Bool {
    now.facts.value(.alarmsHeld, at: now.now)?.trouble == .notSet
  }

  // MARK: - The page

  static func offers(_ state: State, _ now: Snapshot) -> Page {
    let rows = offered(state, now).map { offer in
      let isOff = now.allowed[offer.question] == false
      let end: Row.End =
        if isOn(offer, state, now) { .done(words.isOn) } else if isOff {
          .opens(nil)
        } else { .button(words.turnOn) }
      return Row(
        offer.rawValue, words.name(of: offer),
        detail: isOff ? words.allowInSettings : detail(offer, state, now), end: end)
    }
    return Page(
      .offers, .view, wayOut: .back, step: step(4, state), title: words.whatShouldItDo,
      lead: words.allOptional, parts: rows.isEmpty ? [] : [.rows(rows)],
      main: PageButton("offered", shared.continueOn, .main), evening: state.hour(4))
  }

  /// What it saves them, with its real time where there's one.
  private static func detail(_ offer: Offer, _ state: State, _ now: Snapshot) -> Phrase? {
    let times = LockTimes(now)
    switch offer {
    case .reminder:
      let isOne = times?.weekend == nil && times?.byDay == nil
      let at = isOne ? times?.week.lock.adding(-Numbers.remindBefore) : nil
      return words.reminds(at: at, before: Numbers.remindBefore)
    case .alarm:
      if state.tapped.contains(.alarm), now.allowed[.alarms] == true, didNotSet(now) {
        return words.alarmNotSet
      }
      let (week, weekend) = (times?.week.unlock, times?.weekend?.unlock)
      return week.map { words.wakes(at: $0, weekend: weekend == week ? nil : weekend) }
    case .earlyMornings: return words.fromYourCalendar
    case .lastNight: return words.eachMorning
    }
  }

  // MARK: - Taps

  /// Nil for what this page doesn't answer itself.
  static func answerOffer(_ input: PageInput, _ state: inout State, _ now: Snapshot)
    -> [PageStep]?
  {
    switch input {
    case .tap("offered"): return pastOffers(&state, now)
    case .tap(let id):
      guard let offer = Offer(rawValue: id) else { return nil }
      if isOn(offer, state, now) { return [] }
      state.tapped.insert(offer)
      switch now.allowed[offer.question] {
      case nil: return [.ask(offer.question)]
      // iPhone asks once. After that only its own settings can change the answer.
      case false?: return [.ask(.systemSettings)]
      case true?: return turnOn(offer, &state, now)
      }
    case .answered(let question, let isYes):
      guard let offer = Offer.allCases.first(where: { $0.question == question }) else { return nil }
      return isYes ? turnOn(offer, &state, now) : []
    default: return nil
    }
  }

  /// The alarm goes the way the alarm's own page sends it, so iPhone is given the same one.
  private static func turnOn(_ offer: Offer, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    state.taken.insert(offer)
    guard let line = offer.line else { return [] }
    let add = PageStep.send(.plan(.add(line)))
    guard offer == .alarm else { return [add] }
    return [told(.wakes, "alarm")] + (wasRemoved(line, now) ? [add] : [])
  }

  /// A reminder iPhone won't show isn't promised on the next page. Its switch is there to turn on.
  private static func pastOffers(_ state: inout State, _ now: Snapshot) -> [PageStep] {
    state.kept.sawOffers = true
    let reminder = now.allowed[.notifications] == true ? nil : now.plan?.line(.reminder)
    return (reminder.map { leaveOut($0, &state) } ?? []) + [.go(.firstPlan)]
  }
}
