import Pages
import Promises
import Words

/// "Only at home". The page says what's read before iPhone asks, and it asks only after a tap.
extension LockSettings {
  static func onlyAtHome(_ state: State, _ now: Snapshot, _ words: LockSettingsWords) -> Page {
    let on = now.rules.onlyAtHome
    let access = now.own[.placeAccess] ?? .notAsked
    let works = on && access == .always && now.hasHome
    let lead = !on ? words.onlyChecks : works ? words.appsLockAtHome : words.lockEverywhere
    var parts: [Part] = []
    if !on { parts += [.words(words.awayStaysOpen), .words(words.onlyHomeKept)] }
    if access == .refused {
      parts.append(.words(words.locationIsOff))
    } else if access == .whileOpen, on || state.placeFailed {
      // Precise location off reads as this, and no window helps with it.
      parts.append(.words(words.needsAlways))
    }
    if on, !now.hasHome { parts.append(.words(words.homeNotSet)) }
    // No change is offered while apps are locked: it would wait for the morning.
    if now.lock.isNight {
      parts.append(.note(words.changeAfter))
      return Page(
        .onlyAtHome, .list, wayOut: .back, title: words.onlyAtHome, lead: lead, parts: parts)
    }
    if state.placeFailed, access != .whileOpen { parts.append(.note(words.couldNotTell)) }

    let set = PageButton("set-home", on ? words.setHomeHere : words.turnOnHere, .main)
    let settings = PageButton("settings", words.openSettings, .main)
    let needsSettings = access == .refused || (on && access == .whileOpen && now.hasHome)
    if !needsSettings { parts.append(.note(words.beAtHome)) }
    let away =
      on
      ? PageButton("home-off", words.turnItOff, .outline)
      : PageButton("not-now", words.shared.notNow, .outline)
    return Page(
      .onlyAtHome, .list, wayOut: .back, title: words.onlyAtHome, lead: lead, parts: parts,
      main: needsSettings ? settings : set, others: [away])
  }

  static func tapPlaces(
    _ input: PageInput, _ state: inout State, _ now: Snapshot
  ) -> [PageStep]? {
    guard !now.lock.isNight else { return nil }
    let words = LockSettingsWords()
    switch input {
    case .tap("set-home"):
      state.placeFailed = false
      return [.ask(.location)]
    case .answered(.location, true):
      return [send(.setHome(name: words.homeName))]
    case .tap("home-off"): return [send(.onlyAtHomeOff)]
    case .tap("settings"): return [.ask(.systemSettings)]
    case .tap("not-now"): return [.back]
    case .failed:
      state.placeFailed = true
      return []
    default: return nil
    }
  }

  private static func send(_ order: PlaceOrder) -> PageStep {
    guard let command = try? OwnCommand(PlaceOrder.part, order) else { return .fade }
    return .send(.own(command))
  }
}
