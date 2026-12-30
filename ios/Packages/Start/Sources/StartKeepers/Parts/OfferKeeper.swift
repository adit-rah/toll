import Foundation
import Promises
import QuestionPages
import Start
import Words

/// The words of a change on offer, which only the plan can say. They're in what the pages are shown
/// while the offer is, and nowhere else.
public final class OfferKeeper: MadePart, PlanWordsPart {
  public var changed: () -> Void = {}

  public init(_ context: PartContext) {}

  public func fill(_ snapshot: inout Snapshot) {}

  public func fill(_ snapshot: inout Snapshot, wordedBy plan: any PlanPart) {
    guard let offer = snapshot.offer else { return }
    let said = plan.words(for: offer, name: AppName.current.text, at: snapshot.now)
    // Empty while the plan can't be asked.
    guard !said.title.text.isEmpty else { return }
    snapshot.facts[.offerSaid] = Fact(OfferSaid(offer.id, said), source: .told, asOf: snapshot.now)
  }

  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? { nil }
  public func forget() async {}
}
