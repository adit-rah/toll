import Foundation
import Keeping
import PlanEngine
import Promises
import SavedFiles

/// plan.json, until the plan that uses it is let go. One odd value in it costs that value, and the plan
/// hears which.
struct GatedPlan: PlanStore {
  let store: KeptStore<PlanContents>
  let gate: Gate

  init?(kept: URL, gate: Gate, disk: any Disk = PhoneDisk()) {
    guard
      let store = gate.waiting.store(
        .plan, beside: .waitingPlan, in: kept, format: .plan, join: .whole(), disk: disk)
    else { return nil }
    (self.store, self.gate) = (store, gate)
  }

  func read() -> PlanStored {
    guard gate.isOpen else { return .nothing }
    return switch store.read() {
    case .nothing: .nothing
    case .value(let contents): .contents(contents, lost: [])
    case .part(let contents, let lost): .contents(contents, lost: lost)
    case .shut, .newer, .unreadable: .unreadable
    }
  }

  /// Let go, there's nothing to try again.
  func write(_ contents: PlanContents) -> Bool { !gate.isOpen || store.write(contents) == .saved }

  func write(_ data: Data) {
    if let contents = try? JSONDecoder().decode(PlanContents.self, from: data) {
      _ = write(contents)
    }
  }

  func delete() { if gate.isOpen { store.delete() } }
  func deleteCopies() { if gate.isOpen { store.deleteCopies() } }
}

extension Format where Value == PlanContents {
  static var plan: Self { Format(schema: PlanContents.schema, new: PlanContents()) }
}
