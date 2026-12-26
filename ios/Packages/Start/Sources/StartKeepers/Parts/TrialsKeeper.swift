import BadNightPages
import Foundation
import Promises
import SavedFiles
import Start
import Trials

/// Every 10-day test someone has done, and the one that's on.
public final class TrialsKeeper: Keeper, MadePart {
  public let part = TrialCommand.part
  public var changed: () -> Void = {}
  private let file: AnswersFile<Trials>?
  private var held = Trials()
  private var isRead = false
  /// What was known at the last look. A command says only what was tapped.
  private var around: Around?
  private var told: [String]?

  public init(_ context: PartContext) {
    file = context.kept.flatMap { AnswersFile(.trials, kept: $0, files: context.files) }
  }

  public func fill(_ snapshot: inout Snapshot) {
    let now = Around(snapshot)
    around = now
    read()
    guard isRead else { return }
    // Last night's sleep, and whether life changed, come in whenever the app is open.
    change { $0.look(at: now) }
    snapshot.own.trials = held
    let isOn = held.running(now) != nil
    snapshot.facts[FactKey<Bool>("test.running")] = Fact(isOn, source: .told, asOf: now.now)
    sayToday(now, &snapshot)
    sayReady(now, &snapshot)
  }

  /// What today asks for, for the one line on the Home Screen. Gone before the next morning.
  private func sayToday(_ now: Around, _ snapshot: inout Snapshot) {
    guard held.latest(now) == .running, let change = held.today(now), let trial = held.all.last,
      let count = trial.count(on: now.today, in: now.calendar)
    else { return }
    let ends = now.today.date(at: TimeOfDay(5, 0), in: now.calendar)
    func fact<V>(_ value: V) -> Fact<V> { Fact(value, source: .told, asOf: now.now, ends: ends) }
    snapshot.facts[FactKey<String>("test.habit")] = fact(change.habit.rawValue)
    snapshot.facts[FactKey<[String]>("test.habits")] = fact(
      trial.pair.changes.map(\.habit.rawValue))
    snapshot.facts[FactKey<Int>("test.day")] = fact(count.day)
    snapshot.facts[FactKey<Int>("test.days")] = fact(count.of)
    if let at = change.time.flatMap({ now.today.date(at: $0, in: now.calendar) }) {
      snapshot.facts[FactKey<Date>("test.at")] = fact(at)
    }
  }

  /// How many nights there are to see, for a week. After that they're where the tests are. Never on
  /// the day after a bad night.
  private func sayReady(_ now: Around, _ snapshot: inout Snapshot) {
    guard held.latest(now) == .ready, !snapshot.isRoughDay, let trial = held.all.last,
      let results = Results(trial, in: now.calendar)
    else { return }
    let over = trial.last(in: now.calendar).adding(Self.daysSaid, in: now.calendar)
    guard let ends = over.date(at: TimeOfDay(5, 0), in: now.calendar) else { return }
    snapshot.facts[FactKey<Int>("test.ready")] = Fact(
      results.nights, source: .told, asOf: now.now, ends: ends)
  }

  private static let daysSaid = 7

  public func write(into own: inout OwnState) {
    read()
    if isRead { own.trials = held }
  }

  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    guard case .own(let asked) = command, asked.part == part else { return nil }
    around?.now = now
    carryOut(asked)
    return .done
  }

  public func carryOut(_ command: OwnCommand) {
    read()
    // No page has them before they're read, so nobody has tapped anything yet.
    guard isRead, let around, let asked = command.read(as: TrialCommand.self, for: part) else {
      return
    }
    var dice = Throw(at: around.now)
    change { $0.carryOut(asked, around, using: &dice) }
  }

  public func tellsPlan(_ now: Snapshot) -> [PlanCommand] {
    guard isRead, !held.all.isEmpty else { return [] }
    let new = held.toldToThePlan(Around(now))
    guard new != told else { return [] }
    told = new
    return [.told(question: "test", answers: new)]
  }

  public func forget() {
    held = Trials()
    isRead = false
    told = nil
  }

  private func change(_ what: (inout Trials) -> Void) {
    var new = held
    what(&new)
    guard new != held else { return }
    held = new
    file?.keep(new)
  }

  /// A file that can't be read yet is asked again, never taken for one that isn't there.
  private func read() {
    guard !isRead else { return }
    switch file?.read() {
    case .none, .some(.none): break
    case .kept(let kept): held = kept
    case .unread: return
    }
    isRead = true
  }
}
