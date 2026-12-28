import BadNightPages
import Foundation
import Promises
import SavedFiles
import Start
import Trials

/// Every test someone has done, and the one that's on.
public final class TrialsKeeper: Keeper, MadePart {
  public let part = TrialCommand.part
  public var changed: () -> Void = {}
  private let file: AnswersFile<Trials>?
  private var held = Trials()
  private var isRead = false
  /// What was known at the last look. A command says only what was tapped.
  private var around: Around?
  private var told: [String]?
  /// What was tapped while the file couldn't be opened, with what was known then. One test never starts
  /// over another that's in there.
  private var waiting: [(command: TrialCommand, around: Around)] = []
  /// Nights deleted while it couldn't be opened.
  private var missed: [(night: Night?, calendar: Calendar)] = []

  public init(_ context: PartContext) {
    file = context.kept.flatMap {
      AnswersFile(.trials, kept: $0, files: context.files, format: Self.format)
    }
  }

  /// 2 since a test can run until its answer is clear: a version from before would take one for a
  /// 10-day test and write it back without what it keeps, so it leaves the file alone. Nothing in
  /// an older file has to change.
  public nonisolated static var format: Format<Trials> {
    Format(schema: 2, steps: [1: { $0 }], new: Trials())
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
    snapshot.facts[FactKey<Bool>("test.offer")] = Fact(
      held.mayInvite(now), source: .told, asOf: now.now)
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
    // One that runs until it's clear has no number of days to promise.
    if trial.until == nil { snapshot.facts[FactKey<Int>("test.days")] = fact(count.of) }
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
    if trial.until != nil {
      snapshot.facts[FactKey<Bool>("test.answered")] = Fact(
        true, source: .told, asOf: now.now, ends: ends)
    }
    snapshot.facts[FactKey<Int>("test.ready")] = Fact(
      results.nights, source: .told, asOf: now.now, ends: ends)
  }

  private static let daysSaid = 7

  public func write(into own: inout OwnState) {
    read()
    if isRead { own.trials = held }
  }

  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    forgetNights(command)
    guard case .own(let asked) = command, asked.part == part else { return nil }
    around?.now = now
    carryOut(asked)
    return .done
  }

  /// What's deleted of the nights is deleted here too. The plan carries the command out.
  private func forgetNights(_ command: AppCommand) {
    guard case .plan(.forget(let fact)) = command, let around else { return }
    let one = fact.hasPrefix("lastNight")
    guard
      one || fact.hasPrefix("asleep") || fact.hasPrefix("awake")
        || fact == FactKey<[WakeUp]>.recentWakeUps.id
        || fact == FactKey<[SleepStart]>.recentSleepStarts.id
    else { return }
    let night =
      one ? around.sleeps?.last?.night ?? around.today.adding(-1, in: around.calendar) : nil
    read()
    guard isRead else { return missed.append((night, around.calendar)) }
    change { $0.delete(night, in: around.calendar) }
  }

  public func carryOut(_ command: OwnCommand) {
    read()
    guard let around, let asked = command.read(as: TrialCommand.self, for: part) else { return }
    guard isRead else { return wait(asked, around) }
    carryOut(asked, around)
  }

  /// A "Not now" needs nothing that's in the file, so it's kept for the next opening too.
  private func wait(_ command: TrialCommand, _ around: Around) {
    waiting.append((command, around))
    guard command == .notNow, file?.isUnseen == true else { return }
    var (said, dice) = (Trials(), Throw(at: around.now))
    said.carryOut(command, around, using: &dice)
    file?.keep(said)
  }

  private func carryOut(_ command: TrialCommand, _ around: Around) {
    var dice = Throw(at: around.now)
    change { $0.carryOut(command, around, using: &dice) }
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
    waiting = []
    missed = []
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
    let (tapped, deleted) = (waiting, missed)
    (waiting, missed) = ([], [])
    for one in tapped { carryOut(one.command, one.around) }
    for one in deleted { change { $0.delete(one.night, in: one.calendar) } }
  }
}
