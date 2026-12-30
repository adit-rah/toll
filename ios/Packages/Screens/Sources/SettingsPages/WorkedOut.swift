import Foundation
import Pages
import Promises
import Words

/// Everything known about someone, to see, correct and delete.
public enum WorkedOut: Feature {
  public static let pages: [PageID] = [.workedOut, .known]

  public struct State: Equatable, Sendable {
    var row: KnownRow?
    /// Where they are couldn't be read for their sky.
    var noSky = false
    /// What brings the last deleted line back, until it runs out.
    var undo: Undo?
    var time: TimeOfDay?
  }

  struct Undo: Equatable, Sendable {
    let steps: [PageStep]
    let until: Date
  }

  static let words = KnownWords()
  static var shared: SharedWords { SharedWords() }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    guard id == .known else { return list(state, now) }
    guard let thing = state.row?.thing(now) else {
      return Page(.known, .list, wayOut: .back, title: words.gone)
    }
    return one(thing, state, now)
  }

  static func list(_ state: State, _ now: Snapshot) -> Page {
    let things = KnownRow.all.compactMap { $0.thing(now) }
    func rows(_ things: [KnownThing]) -> [Part] {
      things.isEmpty
        ? []
        : [
          .rows(
            things.map { Row($0.row.id, $0.name, detail: $0.detail, end: .opens($0.value)) })
        ]
    }
    let isTold = { (thing: KnownThing) in thing.detail == shared.youToldTheApp }
    let undo = state.undo.flatMap { $0.until > now.now ? $0 : nil }
    return Page(
      .workedOut, .list, wayOut: .back, title: words.workedOut,
      lead: now.lock.isNight ? words.noTimesAtNight : words.staysHere,
      // Above the rows, where it's seen before it runs out.
      parts: (undo.map { [.undo(id: "undo", words.undo, until: $0.until)] } ?? [])
        + rows(things.filter(isTold)) + rows(things.filter { !isTold($0) }),
      others: now.lock.isNight ? [] : [PageButton("delete-all", words.deleteAll, .delete)])
  }

  private static func one(_ thing: KnownThing, _ state: State, _ now: Snapshot) -> Page {
    var parts: [Part] = thing.value.map { [.words($0)] } ?? []
    if thing.row == .tasks {
      parts = [
        .rows(now.tasks.map { Row($0.id.uuidString, Phrase($0.text), end: .nothing(nil)) })
      ]
      if now.allowed[.reminders] == false, now.tasks.contains(where: { $0.time != nil }) {
        parts.append(.note(words.remindersStay))
      }
    }
    var main: PageButton?
    switch thing.fix {
    case .page(let page):
      let label =
        switch page {
        case .typeTimes, .ramadan: shared.changeTheTimes
        case .somethingBig: words.changeDay
        case .tests, .tasksList: words.openList
        default: words.changeAnswer
        }
      main = PageButton("change", label, .main)
    case .time(let time) where !now.lock.isNight:
      parts = [.timePicker(id: "time", name: thing.name, value: state.time ?? time)]
      main = PageButton("save", shared.save, .main)
    case .yesOrNo(let yes):
      parts = [
        .choices(
          id: "yes", [Choice("yes", shared.yes), Choice("no", shared.no)],
          chosen: [yes ? "yes" : "no"], many: false)
      ]
    case .coffee(let answer) where !now.lock.isNight:
      parts = [
        .choices(
          id: "coffee", KnownWords.Coffee.allCases.map { Choice($0.rawValue, words.coffee($0)) },
          chosen: Set([answer].compactMap { $0 }), many: false)
      ]
    case .sky:
      let skies = (now.own[.skies] ?? []).filter { $0.city != now.sky.city }
      if !skies.isEmpty, !now.lock.isNight {
        parts.append(
          .choices(
            id: "sky", skies.map { Choice($0.city, $0.city.phrase) }, chosen: [], many: false))
      }
      parts.append(.note(words.skyIsOnlyThePicture))
      if !now.lock.isNight {
        parts.append(.note(state.noSky ? words.noPlace : words.onlyCityKept))
        main = PageButton("sky-here", words.useWhereIAm, .main)
      }
    case .time, .coffee, .none: break
    }
    if thing.row == .asleep, now.known(.sleepSettled) == true { parts.append(.note(words.steady)) }
    if thing.row.isFromNights { parts.append(.note(words.goesTogether)) }
    if thing.row == .health { parts.append(.note(words.healthDeleted)) }
    // The city always has to be somewhere. Deleting goes back to the time zone's.
    let mayDelete = !now.lock.isNight && (thing.row != .sky || now.sky.corrected)
    if now.lock.isNight {
      parts.append(.note(words.deleteLater))
    }
    return Page(
      .known, .list, wayOut: .back, title: thing.name, lead: thing.detail, parts: parts, main: main,
      others: mayDelete ? [PageButton("delete", words.delete, .delete)] : [])
  }

  // MARK: - What a tap does

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .tap("delete-all"): return [.go(.deleteEverything)]
    case .leftAlone: return now.lock.isNight ? [.fade] : []
    case .tap("undo"):
      let steps = state.undo.map { $0.until > now.now ? $0.steps : [] } ?? []
      state.undo = nil
      return steps
    case .tap(let id) where page == .workedOut:
      state.row = KnownRow.all.first { $0.id == id }
      state.time = nil
      state.noSky = false
      return state.row == nil ? [] : [.go(.known)]
    default: break
    }
    guard let row = state.row, let thing = row.thing(now) else { return [] }
    switch input {
    case .tap("delete") where !now.lock.isNight:
      let back = row.bringsBack(thing, now)
      state.undo =
        back.isEmpty
        ? nil : Undo(steps: back, until: now.now.addingTimeInterval(Numbers.undoSeconds))
      return row.delete(now) + [.back]
    case .tap("sky-here") where !now.lock.isNight:
      state.noSky = false
      let order = try? OwnCommand(PlaceOrder.part, PlaceOrder.skyHere)
      return order.map { [.send(.own($0))] } ?? []
    case .failed where row == .sky: state.noSky = true
    case .tap("change"):
      if case .page(let page) = thing.fix { return [.go(page)] }
    case .time(_, let time): state.time = time
    case .tap("save"):
      if case .time(let was) = thing.fix { return row.set(.time(state.time ?? was)) + [.back] }
    case .choose("yes", let answer): return row.set(.yes(answer == "yes")) + [.back]
    case .choose("coffee", let answer):
      return [
        .send(.plan(.told(question: PlanQuestion.coffee.rawValue, answers: [answer]))), .back,
      ]
    case .choose("sky", let city):
      let sky = now.own[.skies]?.first { $0.city == city }
      return sky.map { [.send(.window(.setSky($0.chosen))), .back] } ?? []
    default: break
    }
    return []
  }
}

extension SkyPlace {
  /// The same city, as chosen by hand.
  fileprivate var chosen: SkyPlace {
    SkyPlace(
      city: city, latitude: latitude, longitude: longitude, timeZone: timeZone,
      snowyWinters: snowyWinters, corrected: true)
  }
}

extension KnownRow {
  private func tell(_ question: PlanQuestion, _ answers: [String]) -> [PageStep] {
    [.send(.plan(.told(question: question.rawValue, answers: answers)))]
  }

  private func forget<V>(_ fact: FactKey<V>) -> PageStep {
    .send(.plan(.forget(fact: fact.id)))
  }

  func delete(_ now: Snapshot) -> [PageStep] {
    if let steps = deleteKept(now) { return steps }
    return switch self {
    case .coffee: tell(.coffee, [])
    // As if it was never asked: it's asked again before anything a clear no would allow.
    case .health: tell(.health, []) + [forget(.healthAnswer)]
    case .answer(.healthSigns): tell(.healthSigns, []) + [forget(.fallsAsleepInDay)]
    case .answer(.troubleHowOften): [.send(.plan(.set(.troubleSleeping, false)))]
    // Saying nothing leaves these as they are in the plan, or counts as an answer.
    case .answer(let question) where question.isAskedOnce:
      own(.forget(fact: question.toldName))
        + (question == .asFarAsItGoes ? tell(.enough, []) : [])
        + facts.flatMap { own(.forget(fact: $0)) }
    case .answer(let question): tell(question, [])
    case .lastNight: [forget(.lastNightMinutes)]
    case .sky: own(.forget(fact: "sky"))
    case .leaves, .naps, .weekends, .tomorrow, .outside:
      facts.flatMap { own(.forget(fact: $0)) }
    // The plan forgets its nights for any one of these.
    case .asleep, .awake, .asleepFree, .awakeFree, .slept, .fellAsleep, .mornings, .nights,
      .lateNights, .twelveWeeks:
      [forget(.asleep)]
    case .illNights: (now.known(.illNights) ?? []).map { .send(.plan(.notIll($0))) }
    case .test, .bigDay, .ramadan, .workCalendar, .freeTime, .tasks: []
    }
  }

  func set(_ value: KnownValue) -> [PageStep] {
    guard case .answer(let question) = self else {
      return facts.first.map { own(.set(fact: $0, value)) } ?? []
    }
    switch value {
    case .yes(let yes): return tell(question, [yes ? "yes" : "no"])
    case .time(let time): return tell(question, ["\(time.minutes)"])
    case .day, .sky: return []
    }
  }

  /// What puts a deleted line back as it was. Nothing for what came from their nights: the plan can't
  /// unlearn and relearn, and its page says so before it's deleted.
  func bringsBack(_ thing: KnownThing, _ now: Snapshot) -> [PageStep] {
    if let steps = bringsKeptBack(now) { return steps }
    switch self {
    case .coffee:
      if case .coffee(let answer?) = thing.fix { return tell(.coffee, [answer]) }
    case .leaves:
      if case .time(let time) = thing.fix { return set(.time(time)) }
      return own(.set(fact: FactKey.leavingChanges.id, .yes(true)))
    case .naps, .weekends, .outside:
      if case .yesOrNo(let yes) = thing.fix { return set(.yes(yes)) }
    case .answer(.troubleHowOften):
      return tell(.troubleHowOften, now.answers(.troubleHowOften) ?? [])
    case .answer(let question): return now.answers(question).map { tell(question, $0) } ?? []
    case .health:
      // A page is only told whether it was a clear no.
      let clear = now.known(.healthAnswer) == .clear && !now.situation.contains(.healthCaution)
      return tell(.health, now.answers(.health) ?? [clear ? "no" : "skip"])
    case .answer(.healthSigns):
      return tell(.healthSigns, now.answers(.healthSigns) ?? [HealthSign.sleepyByDay.rawValue])
    case .tomorrow:
      return now.known(.firstStartTomorrow).map { set(.time($0)) } ?? []
    case .sky: return [.send(.window(.setSky(now.sky)))]
    case .asleep, .awake, .asleepFree, .awakeFree, .slept, .lastNight, .fellAsleep, .mornings,
      .nights, .lateNights, .twelveWeeks, .illNights, .test, .bigDay, .ramadan, .workCalendar,
      .freeTime, .tasks:
      break
    }
    return []
  }
}
