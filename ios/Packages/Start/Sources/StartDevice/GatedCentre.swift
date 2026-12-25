import Foundation
import Messages

/// iPhone's notification list, until the messages that use it are let go.
struct GatedCentre: NotificationCentre {
  let centre: any NotificationCentre
  let gate: Gate

  func add(_ planned: Planned) async -> Bool {
    guard gate.isOpen, await centre.add(planned) else { return false }
    guard gate.isOpen else {
      // Let go while it was being added.
      await centre.remove([planned.identifier])
      return false
    }
    return true
  }

  func isAllowed() async -> Bool { await centre.isAllowed() }
  func pending() async -> [String] { gate.isOpen ? await centre.pending() : [] }
  func delivered() async -> [String] { gate.isOpen ? await centre.delivered() : [] }
  func remove(_ identifiers: [String]) async {
    if gate.isOpen { await centre.remove(identifiers) }
  }
  func removeDelivered(_ identifiers: [String]) async {
    if gate.isOpen { await centre.removeDelivered(identifiers) }
  }
}
