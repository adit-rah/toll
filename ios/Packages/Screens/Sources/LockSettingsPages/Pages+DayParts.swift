import Foundation
import Promises
import Words

/// The pages behind a daytime lock's rows.
extension LockSettings {
  static func dayName(_ state: State, _ now: Snapshot, _ words: LockSettingsWords) -> Page {
    dayPart(
      .daytimeName, words.lockName,
      [.field(id: "name", value: dayDraft(state, now).name, prompt: words.lockName, spoken: false)],
      now, words)
  }

  static func dayDays(_ state: State, _ now: Snapshot, _ words: LockSettingsWords) -> Page {
    let names = now.calendar.standaloneWeekdaySymbols
    let choices = week.map { Choice(String($0), Phrase(names[$0 - 1])) }
    let chosen = Set(dayDraft(state, now).weekdays.map(String.init))
    return dayPart(
      .daytimeDays, words.days,
      [.choices(id: "days", choices, chosen: chosen, many: true)], now, words)
  }

  static func dayHours(_ state: State, _ now: Snapshot, _ words: LockSettingsWords) -> Page {
    let draft = dayDraft(state, now)
    return dayPart(
      .daytimeHours, words.hours,
      [
        .heading(words.from), .timePicker(id: "from", name: words.from, value: draft.from),
        .heading(words.until), .timePicker(id: "to", name: words.until, value: draft.to),
      ], now, words)
  }

  static func dayPlace(_ state: State, _ now: Snapshot, _ words: LockSettingsWords) -> Page {
    let draft = dayDraft(state, now)
    let choices =
      [Choice("anywhere", words.anywhere)]
      + now.places.map { Choice($0.id.uuidString, Phrase($0.name)) }
    var parts: [Part] = [
      .choices(
        id: "place", choices, chosen: [draft.place?.uuidString ?? "anywhere"], many: false)
    ]
    if now.allowed[.location] == false {
      parts.append(.note(words.placeNotAllowed))
      parts.append(.button(PageButton("settings", words.openSettings, .outline)))
    } else {
      parts.append(
        .field(id: "place-name", value: state.placeName, prompt: words.namePlace, spoken: false))
      let named = !state.placeName.trimmingCharacters(in: .whitespaces).isEmpty
      parts.append(.button(PageButton("here", words.useHere, .outline, enabled: named)))
    }
    return dayPart(.daytimePlace, words.place, parts, now, words)
  }

  private static func dayPart(
    _ id: PageID, _ title: Phrase, _ parts: [Part], _ now: Snapshot, _ words: LockSettingsWords
  ) -> Page {
    if now.lock.isNight {
      return Page(id, .list, wayOut: .back, title: title, lead: words.changeThisAfterUnlock)
    }
    return Page(
      id, .list, wayOut: .back, title: title, parts: parts,
      main: PageButton("done", words.shared.done, .main))
  }

  static func tooMany(_ words: LockSettingsWords) -> Page {
    Page(
      .daytimeMax, .above, wayOut: .back, title: words.tooManyTimes(Numbers.daytimePatterns),
      lead: words.changeOneToAdd,
      main: PageButton("see-locks", words.seeMyLocks, .main))
  }
}
