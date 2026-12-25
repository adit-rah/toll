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
    file = context.kept.flatMap { AnswersFile(.trials, kept: $0, disk: context.disk) }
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
  }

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
