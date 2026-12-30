import Foundation
import Pages
import Promises
import TheDay
import Trials
import Words

/// The rows about what other parts keep in files of their own. Each shows what's in the file, and
/// deleting takes it out of there.
extension KnownRow {
  func keptThing(_ now: Snapshot) -> KnownThing? {
    let words = KnownWords()
    let shared = SharedWords()
    let told = shared.youToldTheApp
    func thing(_ name: Phrase, _ detail: Phrase, _ value: Phrase?, _ fix: KnownThing.Fix)
      -> KnownThing
    { KnownThing(row: self, name: name, detail: detail, value: value, fix: fix) }
    /// "January 9", with the year left out as everywhere.
    func day(_ night: Night) -> String? {
      night.noon(in: now.calendar).map { Format.monthDay($0, in: now.calendar) }
    }

    switch self {
    case .test: return tests(now, words)
    case .bigDay:
      if let big = now.known(.comingUp) {
        let days = [big.first, big.last].compactMap(day)
        let said = big.first == big.last ? days.first : days.joined(separator: " to ")
        return thing(words.bigDay, told, said?.phrase, .page(.somethingBig))
      }
      return now.known(.bigDay).map {
        thing(words.bigDay, told, day($0)?.phrase, .page(.somethingBig))
      }
    case .ramadan:
      return now.known(.ramadan).map {
        thing(words.ramadan, told, day($0.first).map(words.from(day:)), .page(.ramadan))
      }
    case .workCalendar:
      guard let day = now.own.day, let picked = day.kept.picked else { return nil }
      // Its name is iPhone's to say, and only while it lets the app look.
      let value = picked == .none ? shared.noneOfThese : day.work.map { Phrase($0.name) }
      let canChange = now.allowed[.calendar] != false && !now.lock.isNight
      return thing(
        words.whichIsWork, told, value ?? words.answered, canChange ? .page(.workCalendar) : .none)
    case .freeTime:
      if let was = now.known(.freeTimeWas) {
        return thing(shared.freeTime, told, words.wellSpent(was.count { $0 }, of: was.count), .none)
      }
      // Kept without anything having been answered, so it can still be seen and deleted.
      return now.known(.freeMinutes).map {
        thing(shared.freeTime, told, Format.count($0.count, "evening").phrase, .none)
      }
    case .tasks:
      guard !now.tasks.isEmpty else { return nil }
      // The list is only of tonight's, and only read once apps are locked.
      let canChange = !now.lock.isNight && now.tasks.contains { $0.night == now.night }
      return thing(
        shared.tomorrowsTasks, told, Format.count(now.tasks.count, "task").phrase,
        canChange ? .page(.tasksList) : .none)
    default: return nil
    }
  }

  private func tests(_ now: Snapshot, _ words: KnownWords) -> KnownThing? {
    // After a yes to the health question the plan has stopped it, and none is said to run.
    let careful = now.situation.contains(.healthCaution)
    let runs = !careful && now.known(.testRunning) == true
    let all = now.own.trials?.all ?? []
    if !all.isEmpty {
      let opens = now.known(.healthAnswer) == .clear && !careful && !now.lock.isNight
      return KnownThing(
        row: self, name: words.yourTests, detail: runs ? words.youStartedIt : words.fromNights,
        value: runs ? words.running : "\(all.count)".phrase, fix: opens ? .page(.tests) : .none)
    }
    if runs {
      return KnownThing(
        row: self, name: words.test, detail: words.youStartedIt, value: words.running, fix: .none)
    }
    // Once the tests themselves are read, there's nothing beside them.
    guard !careful, now.own.trials == nil, now.answers(.test) != nil else { return nil }
    return KnownThing(
      row: self, name: words.test, detail: SharedWords().youToldTheApp, value: words.answered,
      fix: .none)
  }

  /// Nil for a row whose facts are the plan's or the settings' own.
  func deleteKept(_ now: Snapshot) -> [PageStep]? {
    switch self {
    case .test:
      // The plan was told of the days that differ, and what it was told is kept with the answers.
      return to(TrialCommand.part, TrialCommand.forget)
        + [.send(.plan(.told(question: PlanQuestion.test.rawValue, answers: ["off"])))]
        + own(.forget(fact: PlanQuestion.test.toldName))
    case .bigDay:
      return own(.forget(fact: FactKey.bigDay.id)) + [.send(.plan(.set(.somethingBig, false)))]
    case .ramadan: return [.send(.plan(.set(.ramadan, false)))]
    case .workCalendar: return to(DayCommand.part, DayCommand.forget)
    case .freeTime: return [.send(.evening(.forgetFreeTime))]
    case .tasks: return now.tasks.map { .send(.evening(.deleteTask($0.id))) }
    default: return nil
    }
  }

  /// Nil for the other rows. Empty for what can't be put back as it was.
  func bringsKeptBack(_ now: Snapshot) -> [PageStep]? {
    switch self {
    case .test:
      return now.own.trials?.all.isEmpty == false
        ? []
        : [
          .send(
            .plan(
              .told(question: PlanQuestion.test.rawValue, answers: now.answers(.test) ?? ["on"])))
        ]
    case .bigDay:
      if let big = now.known(.comingUp) {
        // The plan takes only days still ahead.
        return big.first > now.night
          ? [.send(.plan(.comingUp(first: big.first, last: big.last)))] : []
      }
      return now.known(.bigDay).map { set(.day($0)) } ?? []
    case .ramadan: return now.known(.ramadan).map { [.send(.plan(.ramadan($0)))] } ?? []
    case .workCalendar:
      return now.own.day?.kept.picked.map { to(DayCommand.part, DayCommand.pick($0)) } ?? []
    case .tasks:
      // Written again they'd be for the evening it is now.
      guard now.tasks.allSatisfy({ $0.night == now.night }) else { return [] }
      return now.tasks.flatMap { task -> [PageStep] in
        [.send(.evening(.saveTask(id: task.id, text: task.text)))]
          + (task.time.map { [.send(.evening(.remind(task.id, $0)))] } ?? [])
          + (task.done ? [.send(.evening(.tick(task.id, true)))] : [])
      }
    case .freeTime: return []
    default: return nil
    }
  }

  private func to(_ part: String, _ command: some Encodable) -> [PageStep] {
    (try? OwnCommand(part, command)).map { [.send(.own($0))] } ?? []
  }
}
