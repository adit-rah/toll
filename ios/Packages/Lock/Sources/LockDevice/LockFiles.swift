import Foundation
import LockRules

/// The lock's files. What can't be read is kept beside the new one before anything takes its place, and
/// a file from a newer version is never written.
struct LockFiles {
  static let book = "lock.json"
  /// Until when apps are locked, for a wake that can't read the rest. Written after the book, so where
  /// it is there was one.
  static let spare = "lock-spare.json"
  /// This version's own, next to a file from a newer one.
  static let beside = "lock-beside.json"
  /// There while a program is looking at the lock.
  static let looking = "lock-looking"
  static let schema = 1

  let disk: any LockDisk

  private struct Written: Codable {
    var schema: Int
    var value: LockBook
  }
  private struct Version: Decodable {
    var schema: Int
  }

  /// `isShut` is whether iPhone holds apps shut for this lock.
  func read(isShut: () -> Bool) -> LockRead {
    switch disk.look(at: Self.book) {
    case .shut: return .unreadable(spare())
    case .nothing:
      if disk.look(at: Self.spare) != .nothing { return .none(spare(), hadOne: true) }
      if disk.hasEarlierLock() { return .earlier }
      return .none(nil, hadOne: isShut())
    case .data(let data):
      guard let schema = try? JSONDecoder().decode(Version.self, from: data).schema,
        let (book, lost) = Self.decode(data)
      else { return keepAside(data) ? .none(spare(), hadOne: true) : .unreadable(spare()) }
      if schema > Self.schema { return .newer(book, mine: mine()) }
      guard lost.isEmpty || keepAside(data) else { return .unreadable(spare()) }
      return .book(book, lost: lost)
    }
  }

  /// For whoever only shows what's there: nothing is kept aside, and nothing is written.
  func peek() -> LockBook? {
    guard case .data(let data) = disk.look(at: Self.book), let (book, _) = Self.decode(data),
      let schema = try? JSONDecoder().decode(Version.self, from: data).schema
    else { return nil }
    guard schema > Self.schema, let mine = mine() else { return book }
    return book.isLater(than: mine) ? book : mine
  }

  func write(_ book: LockBook, spare: LockSpare, beside: Bool) -> Bool {
    let written = Written(schema: Self.schema, value: book)
    guard let data = try? JSONEncoder().encode(written),
      disk.put(data, at: beside ? Self.beside : Self.book)
    else { return false }
    if let data = try? JSONEncoder().encode(spare) { _ = disk.put(data, at: Self.spare) }
    return true
  }

  private static func decode(_ data: Data) -> (LockBook, lost: [String])? {
    let lost = LockBook.Lost()
    let decoder = JSONDecoder()
    if let key = LockBook.lost { decoder.userInfo[key] = lost }
    return (try? decoder.decode(Written.self, from: data)).map { ($0.value, lost.parts) }
  }

  private func mine() -> LockBook? {
    guard case .data(let data) = disk.look(at: Self.beside) else { return nil }
    return Self.decode(data)?.0
  }

  private func spare() -> LockSpare? {
    guard case .data(let data) = disk.look(at: Self.spare) else { return nil }
    return try? JSONDecoder().decode(LockSpare.self, from: data)
  }

  /// The first two that were lost stay, and the newest.
  private func keepAside(_ data: Data) -> Bool {
    let names = (1...3).map { "lock.aside-\($0).json" }
    let looks = names.map { disk.look(at: $0) }
    if looks.contains(.data(data)) { return true }
    let free = zip(names, looks).first { $0.1 == .nothing }?.0
    return disk.put(data, at: free ?? names[2])
  }
}
