import Promises
import QuestionPages

extension FactKey where Value == TimeOfDay {
  fileprivate static var leavesHome: Self { .init("leaves.weekday") }
}

extension FactKey where Value == Bool {
  fileprivate static var leavingChanges: Self { .init("leaves.changes") }
}

/// When someone usually leaves home, which the messages time the morning by.
public final class LeavingKeeper: SavedKeeper<LeavingKept>, MadePart {
  public init(_ context: PartContext) {
    super.init("leaving", in: .leaving, context) { $0.keepLeaving($1) }
  }

  override func tell(_ snapshot: inout Snapshot) {
    guard let kept = snapshot.own.leaving else { return }
    let facts = kept.facts(asOf: snapshot.now)
    snapshot.facts[.leavesHome] = facts[.leavesHome]
    snapshot.facts[.leavingChanges] = facts[.leavingChanges]
  }
}
