import Foundation
import Promises
import Words

/// The plan, a page for each line, and what has changed in it so far.
public enum YourPlan: Feature {
  public static let pages: [PageID] =
    [.yourPlan, .planSoFar] + PlanLineKind.allCases.map(PageID.why)
    + PlanLineKind.pickedHere.map(PageID.change)

  public struct State: Equatable, Sendable {
    /// The line's page was opened from the plan, so taking a line out goes back to it.
    var fromPlan = false
    var picked: TimeOfDay?
    var undo: Undo?
    var asked: Asked?

    /// What puts things back.
    struct Undo: Equatable, Sendable {
      var commands: [PlanCommand]
      var until: Date
    }

    /// A time that was saved, to tell whether the plan took it.
    struct Asked: Equatable, Sendable {
      var kind: PlanLineKind
      var time: TimeOfDay
      var at: Date
    }
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let words = PlanPageWords()
    if id == .planSoFar { return SoFar.page(now, words) }
    if let kind = PlanLineKind.allCases.first(where: { PageID.why($0) == id }) {
      return Why.page(kind, state, now, words)
    }
    if let kind = PlanLineKind.pickedHere.first(where: { PageID.change($0) == id }) {
      return ChangeTime.page(kind, state, now, words)
    }
    return PlanList.page(state, now, words)
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    // Once apps are locked, a phone left face up goes dark.
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    if input == .tap("undo") { return undo(&state, now) }
    if page == .yourPlan { return planTap(input, &state, now) }
    if let kind = PlanLineKind.allCases.first(where: { PageID.why($0) == page }) {
      return whyTap(input, kind, &state, now)
    }
    if let kind = PlanLineKind.pickedHere.first(where: { PageID.change($0) == page }) {
      return changeTap(input, kind, &state, now)
    }
    return []
  }

  private static func planTap(_ input: PageInput, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    guard case .tap(let id) = input else { return [] }
    switch id {
    case "setup": return [.go(.setup)]
    // The app's own command: read the plan again.
    case "try-again":
      return (try? OwnCommand("app", "tryAgain")).map { [.send(.own($0))] } ?? []
    case "not-working": return [.go(.notWorking)]
    case "how-sleep-works": return [.go(.howSleepWorks)]
    case "bed": return [.go(.typeTimes)]
    default: break
    }
    if let kind = PlanLineKind(rawValue: id) {
      state.fromPlan = true
      state.picked = nil
      return [.go(.why(kind))]
    }
    if let kind = PlanLineKind.allCases.first(where: { "add-\($0.rawValue)" == id }) {
      return add(kind, &state, now)
    }
    return []
  }

  private static func whyTap(
    _ input: PageInput, _ kind: PlanLineKind, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .tap("change"):
      state.picked = nil
      return [.go(kind.changePage)]
    case .tap("take-out"):
      guard !now.lock.isNight, let line = now.plan?.line(kind) else { return [] }
      var back: [PlanCommand] = [.add(kind)]
      if line.byHand, let time = line.time { back.append(.setLine(kind, time, ends: line.ends)) }
      state.undo = .init(commands: back, until: now.now.addingTimeInterval(Numbers.undoSeconds))
      return [.send(.plan(.remove(kind))), state.fromPlan ? .back : .go(.yourPlan)]
    case .tap("add"): return add(kind, &state, now)
    case .tap("keep"):
      guard !now.lock.isNight, let line = now.plan?.line(kind), let name = now.keptName(line),
        let command = try? OwnCommand(OwnState.keptTimesPart, name)
      else { return [] }
      return [.send(.own(command))]
    case .tap("setup"): return [.go(.setup)]
    case .tap("sources"): return [.go(.factsFrom)]
    case .tap("alarm"): return [.go(.why(.alarm))]
    default: return []
    }
  }

  private static func changeTap(
    _ input: PageInput, _ kind: PlanLineKind, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .time(_, let time):
      state.picked = time
      return []
    case .tap("save"):
      guard !now.lock.isNight, let line = now.plan?.line(kind) else { return [.back] }
      guard let time = state.picked ?? ChangeTime.shown(line, now), time != line.time else {
        return [.back]
      }
      // Without a time of their own before, only taking it out and back gives the plan's again.
      let back: [PlanCommand] =
        if line.byHand, let old = line.time {
          [.setLine(kind, old, ends: line.ends)]
        } else {
          [.remove(kind), .add(kind)]
        }
      state.undo = .init(commands: back, until: now.now.addingTimeInterval(Numbers.undoSeconds))
      state.asked = .init(kind: kind, time: time, at: now.now)
      return [.send(.plan(.setLine(kind, time, ends: line.ends))), .back]
    default: return []
    }
  }

  private static func add(_ kind: PlanLineKind, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    guard !now.lock.isNight else { return [] }
    state.undo = .init(
      commands: [.remove(kind)], until: now.now.addingTimeInterval(Numbers.undoSeconds))
    return [.send(.plan(.add(kind)))]
  }

  private static func undo(_ state: inout State, _ now: Snapshot) -> [PageStep] {
    guard let undo = state.undo, undo.until > now.now, !now.lock.isNight else { return [] }
    state.undo = nil
    state.asked = nil
    return undo.commands.map { .send(.plan($0)) }
  }
}

extension YourPlan.State {
  /// "Undo", while it can still be tapped. Taking it back removes a line, which isn't for the night.
  func undoPart(_ now: Snapshot, _ words: PlanPageWords) -> [Part] {
    guard let undo, undo.until > now.now, !now.lock.isNight else { return [] }
    return [.undo(id: "undo", words.undo, until: undo.until)]
  }
}
