import Foundation
import Promises
import SavedFiles
import Start
import TravelPages

/// Which change of clock someone has been told of, and the page that tells them of a new one.
public final class TravelKeeper: Keeper, MadePart {
  private let told: SavedKeeper<Night>
  /// Put away without an answer, the page doesn't come back until the app is started again.
  private var offered: Night?

  public init(_ context: PartContext) {
    told = SavedKeeper(OwnState.travelPart, in: .zoneSaid, context) { $0.keepZone($1) }
  }

  public var part: String { told.part }
  public var changed: () -> Void {
    get { told.changed }
    set { told.changed = newValue }
  }
  public func carryOut(_ command: OwnCommand) { told.carryOut(command) }
  public func write(into own: inout OwnState) { told.write(into: &own) }

  public func forget() async {
    offered = nil
    await told.forget()
  }

  public func due(in snapshot: Snapshot) -> PageID? {
    guard !snapshot.lock.isNight, snapshot.hasNewZoneToSay,
      let night = snapshot.facts.value(.zoneChanged, at: snapshot.now), night != offered
    else { return nil }
    offered = night
    return .newZone
  }
}
