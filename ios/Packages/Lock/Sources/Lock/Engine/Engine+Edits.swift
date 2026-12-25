import Foundation

extension Engine {
  static func validate(_ block: Block, in state: some LockHost, config: LockConfig) -> CommandError?
  {
    guard block.schedule.isValid else { return .invalidSchedule }
    if !block.isSleep, !Block.isValidName(block.name, config: config) { return .invalidName }
    let others = state.blocks.filter { $0.id != block.id }
    if block.isSleep, others.contains(where: \.isSleep) { return .noSleepBlock }
    if others.count + 1 > config.blocks.max { return .tooManyBlocks }
    if others.map(\.appCount).reduce(block.appCount, +) > config.blocks.maxApps {
      return .tooManyApps
    }
    if block.keptOpenCount > config.blocks.maxKeptOpen { return .tooManyKeptOpen }
    if scheduledWindows((others + [block]).map(state.locking)).count > config.blocks.maxWindows {
      return .tooManyWindows
    }
    if let place = block.place, state.place(place) == nil, state.pendingPlaces[place] == nil {
      return .unknownPlace
    }
    return nil
  }

  public static func upsert(_ block: Block, in blocks: inout [Block]) {
    if let index = blocks.firstIndex(where: { $0.id == block.id }) {
      blocks[index] = block
    } else {
      blocks.append(block)
    }
  }

  static func upsert(_ place: Place, in places: inout [Place]) {
    if let index = places.firstIndex(where: { $0.id == place.id }) {
      places[index] = place
    } else {
      places.append(place)
    }
  }

  /// A moved region forgets its presence: the monitor reports afresh for the new circle.
  static func movePlace(_ place: Place, in state: inout some LockHost) {
    if let old = state.place(place.id), !old.sameRegion(as: place) {
      state.presence[place.id] = nil
    }
    upsert(place, in: &state.places)
  }

  static func remove(_ id: BlockID, from state: inout some LockHost) {
    let held = places(of: id, in: state)
    state.blocks.removeAll { $0.id == id }
    state.runtime.lastEnd[id] = nil
    state.pending[id] = nil
    state.supplies[id] = nil
    forget(held, in: &state)
  }

  /// The places a block holds, stored and held, that a change to it may let go of. Never the Sleep
  /// block's: "Use anywhere" keeps Home (set-home.md).
  static func places(of id: BlockID, in state: some LockHost) -> Set<PlaceID> {
    guard let block = state.block(id), !block.isSleep else { return [] }
    return Set([block.place, state.pending[id]?.block?.place].compactMap { $0 })
  }

  /// Of these, the places no block uses, stored or held, are forgotten with their presence and any
  /// held move: iOS stops watching them, and they no longer count toward the 20 (the app review).
  /// Only the places a change just let go of: a new block's place is saved before the block, and a
  /// wake may come between.
  static func forget(_ places: Set<PlaceID>, in state: inout some LockHost) {
    let held = state.pending.values.compactMap { $0.block?.place }
    let gone = places.subtracting(state.blocks.compactMap(\.place) + held)
    guard !gone.isEmpty else { return }
    state.places.removeAll { gone.contains($0.id) }
    for id in gone {
      state.presence[id] = nil
      state.pendingPlaces[id] = nil
    }
  }
}

extension SavedLock.PendingEdit {
  /// The block a held save would store; nil for a held delete.
  var block: Block? {
    if case .save(let block) = self { block } else { nil }
  }
}
