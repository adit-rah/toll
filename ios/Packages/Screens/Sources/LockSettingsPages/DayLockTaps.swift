import Foundation
import Promises

extension LockSettings {
  /// What a tap on a daytime lock's pages does. Nil when it isn't one of theirs.
  static func dayTap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep]? {
    switch input {
    case .tap("add"):
      (state.day, state.placeName) = (DayDraft(at: now.now), "")
      return [.go(.daytimeLock)]
    case .tap(let id) where id.hasPrefix("daytime-"):
      guard let lock = now.daytime.first(where: { daytimeID($0) == id }) else { return [] }
      (state.day, state.placeName) = (DayDraft(lock), "")
      return [.go(.daytimeLock)]
    case .tap("undo-delete"):
      guard let lock = state.deleted?.lock, now.after(.saveDaytime(lock)) != nil else { return [] }
      state.deleted = nil
      return [.send(.lock(.saveDaytime(lock)))]
    default:
      break
    }
    guard page.isDaytime else { return nil }
    if case .leftAlone = input { return nil }
    // The way back is always open.
    if case .tap("see-locks") = input { return [.back, .back] }
    // Nothing is changed once a lock is on.
    guard !now.lock.isNight else { return [] }
    var draft = dayDraft(state, now)
    defer { state.day = draft }
    switch input {
    case .tap("name"): return [.go(.daytimeName)]
    case .tap("days"): return [.go(.daytimeDays)]
    case .tap("hours"): return [.go(.daytimeHours)]
    case .tap("place"): return [.go(.daytimePlace)]
    case .tap("day-apps"): return own(.chooseApps(draft.id))
    case .toggle("on", let on): draft.on = on
    case .type("name", let text): draft.name = String(text.prefix(Numbers.longestName))
    case .type("place-name", let text): state.placeName = String(text.prefix(Numbers.longestName))
    case .choose("days", let day):
      guard let day = Int(day) else { return [] }
      draft.weekdays.formSymmetricDifference([day])
    case .time("from", let time): draft.from = time
    case .time("to", let time): draft.to = time
    case .choose("place", let id): draft.place = UUID(uuidString: id)
    case .tap("here"):
      let name = state.placeName.trimmingCharacters(in: .whitespaces)
      guard !name.isEmpty else { return [] }
      guard now.allowed[.location] == true else { return [.ask(.location)] }
      return here(name, &draft, now)
    case .answered(.location, true):
      let name = state.placeName.trimmingCharacters(in: .whitespaces)
      return name.isEmpty ? [] : here(name, &draft, now)
    case .tap("settings"): return [.ask(.systemSettings)]
    case .tap("done"): return [.back]
    case .tap("save-day"):
      guard draft.problem == nil else { return [] }
      if draft.isOneTooMany(among: now.daytime) { return [.go(.daytimeMax)] }
      return [.send(.lock(.saveDaytime(draft.lock))), .back]
    case .tap("skip-day"): return [.send(.lock(.skipDaytimeToday(draft.id))), .back]
    case .tap("unskip"): return [.send(.lock(.unskipDaytime(draft.id))), .back]
    case .tap("delete"):
      guard let lock = saved(draft.id, now) else { return [] }
      state.deleted = Deleted(lock: lock, at: now.now)
      return [.send(.lock(.deleteDaytime(lock.id))), .back]
    default: return []
    }
    return []
  }

  private static func here(_ name: String, _ draft: inout DayDraft, _ now: Snapshot) -> [PageStep] {
    let id = DayDraft(at: now.now).id
    draft.place = id
    return own(.savePlaceHere(id, name: name))
  }

  private static func own(_ ask: DayLockAsk) -> [PageStep] {
    (try? OwnCommand(DayLockAsk.part, ask)).map { [.send(.own($0))] } ?? []
  }
}

extension PageID {
  var isDaytime: Bool {
    [.daytimeLock, .daytimeName, .daytimeDays, .daytimeHours, .daytimePlace, .daytimeMax]
      .contains(self)
  }
}
