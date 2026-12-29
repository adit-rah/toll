import Foundation
import Keeping
import PlanEngine
import Promises
import SavedFiles

/// plan.json, until the plan that uses it is let go. One odd value in it costs that value, and the plan
/// hears which.
struct GatedPlan: PlanStore {
  private let under: KeptStore<PlanContents>
  private let store: any Storing<PlanContents>
  let gate: Gate
  private let afterSaving: @Sendable (@escaping @Sendable () -> Void) -> Void

  init?(kept: URL, gate: Gate, disk: any Disk = PhoneDisk(), files: BehindFiles? = nil) {
    guard
      let under = KeptFiles(disk: disk, { gate.waiting }).open(
        .plan, in: kept, format: .plan, join: .whole())
    else { return nil }
    self.under = under
    store = files?.behind(.plan, in: kept, under) ?? under
    self.gate = gate
    afterSaving = { work in
      if let files { files.afterSaving(.plan, in: kept, work) } else { work() }
    }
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
  /// Not before: writing over a file that had something odd in it leaves a copy of it.
  func deleteCopies() {
    afterSaving { [gate, under] in if gate.isOpen { under.deleteCopies() } }
  }
}

extension Format where Value == PlanContents {
  static var plan: Self { Format(schema: PlanContents.schema, new: PlanContents()) }
}
