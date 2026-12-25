import Foundation
import SavedFiles
import Synchronization

/// A store as `Waiting` sees it.
protocol Retried: AnyObject, Sendable {
  var id: Saved.ID { get }
  func tryAgain()
  func unsaved() -> Unsaved?
  func lost() -> Lost?
  func shut()
}

/// Everything that's waiting to be saved. One for each set of parts: "Delete everything" shuts it, and
/// what comes after starts with a new one.
public final class Waiting: Sendable {
  private let stores = Mutex((isOpen: true, all: [any Retried]()))
  private let clock: @Sendable () -> Date

  public init(clock: @escaping @Sendable () -> Date) { self.clock = clock }

  /// The same one again for the same file, or two would each think they know what's in it. Nil once
  /// it's shut.
  public func store<Value: Codable & Sendable & Equatable>(
    _ saved: Saved, beside: Saved, in folder: URL, format: Format<Value>, join: Join<Value>,
    disk: any Disk = PhoneDisk()
  ) -> KeptStore<Value>? {
    stores.withLock { stores in
      guard stores.isOpen else { return nil }
      if let one = stores.all.first(where: { $0.id == saved.id }) {
        return one as? KeptStore<Value>
      }
      guard
        let store = KeptStore(
          saved, beside: beside, in: folder, format: format, join: join, disk: disk, clock: clock)
      else { return nil }
      stores.all.append(store)
      return store
    }
  }

  /// On coming to the front, and when iPhone lets files be opened again. It may take as long as the
  /// disk does, so never on the main thread.
  public func tryAgain() { for store in stores.withLock({ $0.all }) { store.tryAgain() } }

  /// What isn't saved, longest first.
  public func unsaved() -> [Unsaved] {
    stores.withLock { $0.all }.compactMap { $0.unsaved() }
      .sorted { ($0.since, $0.file) < ($1.since, $1.file) }
  }

  /// What couldn't be read any more, since these parts were started.
  public func lost() -> [Lost] {
    stores.withLock { $0.all }.compactMap { $0.lost() }.sorted {
      ($0.at, $0.file) < ($1.at, $1.file)
    }
  }

  /// Before everything is deleted. Nothing in it is written from here on, and it waits for nothing.
  public func shut() {
    let all = stores.withLock { stores in
      defer { stores = (false, []) }
      return stores.all
    }
    for store in all { store.shut() }
  }
}
