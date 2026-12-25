import Foundation
import PlanEngine
import PlanEngineDevice

/// plan.json, until the plan that uses it is let go.
struct GatedPlan: PlanStore {
  let file: PlanFile
  let gate: Gate

  func read() -> PlanStored { gate.isOpen ? file.read() : .nothing }
  func write(_ data: Data) { if gate.isOpen { file.write(data) } }
  func delete() { if gate.isOpen { file.delete() } }
  func deleteCopies() { if gate.isOpen { file.deleteCopies() } }
}
