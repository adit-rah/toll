import Foundation
import LockRules
import Promises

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
  /// When the second line of a locked app's menu was tapped, for the app that opens after it.
  static let line = "lock-line"
  /// The way out that opened apps without asking the lock: the name its timer has. It's there before they
  /// open, so a look that knows nothing of it can tell. Whoever writes it waits for nobody.
  static let out = "lock-out"
  /// What the widget reads, `WidgetAnswer.name`. Written out for the check on who writes what.
  static let answer = "widget-answer.json"
  static let schema = 1

  let disk: any LockDisk
  var last: LastBook?

  private struct Written: Codable {
    var schema: Int
    var value: LockBook
  }
  private struct Version: Decodable {
    var schema: Int
  }

  /// `wasHere` is whether iPhone still has a shield or a timer of this lock's. `keeps` is false for whoever only shows
  /// what's there: nothing is put aside.
  func read(keeps: Bool = true, wasHere: () -> Bool) -> LockRead {
    switch disk.look(at: Self.book) {
    case .shut: return .unreadable(spare())
    case .nothing:
      last?.forget()
      if disk.look(at: Self.spare) != .nothing { return .none(spare(), hadOne: true) }
      if disk.hasEarlierLock() { return .earlier }
      return .none(nil, hadOne: wasHere())
    case .data(let data):
      if !keeps, let (book, lost) = last?.book(in: data) { return .book(book, lost: lost) }
      guard let schema = try? JSONDecoder().decode(Version.self, from: data).schema,
        let (book, lost) = Self.decode(data)
      else {
        return !keeps || keepAside(data) ? .none(spare(), hadOne: true) : .unreadable(spare())
      }
      if schema > Self.schema { return .newer(book, mine: mine()) }
      guard lost.isEmpty || !keeps || keepAside(data) else { return .unreadable(spare()) }
      if !keeps { last?.keep(book, lost, from: data) }
      return .book(book, lost: lost)
    }
  }

  func write(_ book: LockBook, spare: LockSpare, beside: Bool) -> Bool {
    let written = Written(schema: Self.schema, value: book)
    guard let data = try? JSONEncoder().encode(written),
      disk.put(data, at: beside ? Self.beside : Self.book)
    else { return false }
    write(spare)
    return true
  }
  func write(_ spare: LockSpare) {
    if let data = try? JSONEncoder().encode(spare) { _ = disk.put(data, at: Self.spare) }
  }

  func forget() -> Bool {
    // The spare first. If it's all that's left, it says that a book was lost, and what's shut stays shut for it.
    let names = [Self.spare, Self.book, Self.answer, Self.beside, Self.line, Self.out] + Self.aside
    for name in names { disk.remove(name) }
    return names.allSatisfy { disk.look(at: $0) == .nothing }
  }

  func leave(_ answer: WidgetAnswer) {
    if let data = try? JSONEncoder().encode(answer) { _ = disk.put(data, at: Self.answer) }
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

  func spare() -> LockSpare? {
    guard case .data(let data) = disk.look(at: Self.spare) else { return nil }
    return try? JSONDecoder().decode(LockSpare.self, from: data)
  }

  func wayOut() -> String? {
    guard case .data(let data) = disk.look(at: Self.out) else { return nil }
    return String(decoding: data, as: UTF8.self)
  }

  static func aside(_ number: Int) -> String { "lock.aside-\(number).json" }
  private static let aside = (1...LockNumbers.asides).map(aside)
  func asides() -> Set<Int> {
    Set((1...LockNumbers.asides).filter { disk.look(at: Self.aside($0)) != .nothing })
  }

  /// For a book that can't even be opened.
  func setAside() -> String? {
    let name = Self.aside.first { disk.look(at: $0) == .nothing } ?? Self.aside[2]
    return disk.move(Self.book, to: name) ? name : nil
  }
  func putBack(_ aside: String) {
    guard disk.look(at: Self.book) == .nothing else { return }
    _ = disk.move(aside, to: Self.book)
  }

  /// The first two that were lost stay, and the newest. Which app was asked for isn't kept that long.
  private func keepAside(_ data: Data) -> Bool {
    let data = data.withoutMarks
    let names = Self.aside
    let looks = names.map { disk.look(at: $0) }
    if looks.contains(.data(data)) { return true }
    let free = zip(names, looks).first { $0.1 == .nothing }?.0
    return disk.put(data, at: free ?? names[2])
  }
}
