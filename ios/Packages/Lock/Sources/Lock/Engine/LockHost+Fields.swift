import Foundation

// The lock's fields, read and written on its host as if they were there.
extension LockHost {
  public var blocks: [Block] {
    get { lock.blocks }
    set { lock.blocks = newValue }
  }
  public var places: [Place] {
    get { lock.places }
    set { lock.places = newValue }
  }
  public var presence: [PlaceID: Presence] {
    get { lock.presence }
    set { lock.presence = newValue }
  }
  public var location: LocationMode {
    get { lock.location }
    set { lock.location = newValue }
  }
  public var pending: [BlockID: SavedLock.PendingEdit] {
    get { lock.pending }
    set { lock.pending = newValue }
  }
  public var pendingPlaces: [PlaceID: Place] {
    get { lock.pendingPlaces }
    set { lock.pendingPlaces = newValue }
  }
  public var door: Door? {
    get { lock.door }
    set { lock.door = newValue }
  }
  public var doorAskedAt: Date? {
    get { lock.doorAskedAt }
    set { lock.doorAskedAt = newValue }
  }
  public var doorAskedFor: BlockID? {
    get { lock.doorAskedFor }
    set { lock.doorAskedFor = newValue }
  }
  public var supplies: [BlockID: UnlockSupply] {
    get { lock.supplies }
    set { lock.supplies = newValue }
  }
  public var setupFinishedAt: Date? {
    get { lock.setupFinishedAt }
    set { lock.setupFinishedAt = newValue }
  }
  public var screenTimeAllowed: Bool? {
    get { lock.screenTimeAllowed }
    set { lock.screenTimeAllowed = newValue }
  }
  public var offs: [DuskOff] {
    get { lock.offs }
    set { lock.offs = newValue }
  }
  public var runtime: RuntimeState {
    get { lock.runtime }
    set { lock.runtime = newValue }
  }

  public var sleepBlock: Block? { lock.sleepBlock }
  public var isBlocking: Bool { lock.isBlocking }
  public var activeBlocks: [Block] { lock.activeBlocks }
}
