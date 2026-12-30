import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// How often the app's own look at the lock opens a file, and what it goes by.
struct OneReadingTests {
  /// Counts what's opened by whoever made it, and holds only a file. The status has the phone asked behind
  /// it, which reads too, sooner or later.
  private final class Folder: LockDisk, ScreenTime, Sendable {
    let files: Mutex<[String: Data]>
    let opened = Mutex(0)
    private let maker = ObjectIdentifier(Thread.current)
    let turn = OneAtATime()
    init(_ book: Data?) { files = Mutex(book.map { [LockFiles.book: $0] } ?? [:]) }

    func look(at name: String) -> OnDisk {
      if ObjectIdentifier(Thread.current) == maker { opened.withLock { $0 += 1 } }
      return files.withLock { $0[name] }.map(OnDisk.data) ?? .nothing
    }
    func put(_ data: Data, at name: String) -> Bool {
      files.withLock { $0[name] = data }
      return true
    }
    func remove(_ name: String) { files.withLock { $0[name] = nil } }
    func move(_ name: String, to other: String) -> Bool { false }
    // Only one look at a time.
    func stamp(of name: String) -> Stamp {
      files.withLock { $0[name] }.map { .file([$0.hashValue]) } ?? .none
    }
    func hasEarlierLock() -> Bool { false }
    func timers() -> [String] { [] }
    func start(_ name: String, _ hours: TimerHours) -> Bool { true }
    func stop(_ names: [String]) {}
    func shut(_ shield: String, _ apps: AppChoice) {}
    func open(_ shield: String) {}
    func isShut(_ shield: String) -> Bool { false }
    func canRead(_ apps: AppChoice) -> Bool { true }
  }

  private func here(_ folder: Folder, _ last: LastBook?) -> LockHere {
    LockHere.madeUp(
      phone: "this phone", access: { .allowed }, lastBook: last, alone: folder.turn.alone,
      make: { PhoneLock(folder, folder, in: .current, $0, lastBook: $1) })
  }

  private func book(asking command: LockCommand? = nil) throws -> Data {
    let lived = Lived(onIPhone: true)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    if let command { lived.send(command) }
    let phone = try #require(lived.phone as? MadeUpIPhone)
    return try #require(phone.files[LockFiles.book])
  }

  /// On a Mac a lock that isn't told whose turn it is takes that Mac's one folder, and a look that's stuck
  /// on one made-up phone then holds up all the others.
  @Test func everyMadeUpPhoneHasAFolderOfItsOwn() throws {
    let tests = URL(filePath: #filePath).deletingLastPathComponent()
    let made = try FileManager.default.contentsOfDirectory(
      at: tests, includingPropertiesForKeys: nil
    )
    .filter { $0.pathExtension == "swift" }
    .flatMap { file in
      try String(contentsOf: file, encoding: .utf8).split(separator: "\n")
        .filter { $0.contains("LockHere" + "(") }.map { _ in file.lastPathComponent }
    }
    #expect(made == ["Stuck.swift"], "use LockHere.madeUp")
  }

  @Test func oneLookOpensTheFileTwice() throws {
    let folder = Folder(try book())
    let lock = here(folder, LastBook(WayOutUsed()))
    let notes = lock.notes()
    _ = lock.status(at: Date())
    #expect(folder.opened.withLock { $0 } == 2)
    #expect(notes.usual == lock.usual() && notes.usual != nil)
    #expect(notes.rules == lock.rules() && notes.daytime == lock.daytime())
    #expect(notes.nights == lock.nights() && notes.places == lock.places())
  }

  /// The monitor and the widget's buttons write the same file.
  @Test func whatAnotherProgramWroteIsSeenAtOnce() throws {
    let last = LastBook(WayOutUsed())
    let folder = Folder(try book())
    let lock = here(folder, last)
    #expect(lock.rules().unlocksAWeek == 3)
    let first = try #require(folder.files.withLock { $0[LockFiles.book] })
    #expect(last.book(in: first) != nil)
    let next = try book(asking: .setRules(NightRules(unlocksAWeek: 1)))
    _ = folder.put(next, at: LockFiles.book)
    #expect(lock.rules().unlocksAWeek == 1 && last.book(in: first) == nil)
    // Nothing of a lock that was deleted is kept, or shown.
    folder.remove(LockFiles.book)
    #expect(lock.usual() == nil && last.book(in: next) == nil)
  }

  @Test func aBrokenFileIsNeverTakenForTheLastOne() throws {
    let whole = try book()
    let folder = Folder(whole)
    let lock = here(folder, LastBook(WayOutUsed()))
    #expect(lock.usual() != nil)
    _ = folder.put(whole.dropLast(20), at: LockFiles.book)
    #expect(lock.usual() == nil)
    _ = folder.put(whole, at: LockFiles.book)
    #expect(lock.usual() != nil)
  }

  /// Somebody else's word for an app, the same each time it's asked.
  @Test func aMarkOnlyTellsOneAppFromAnother() {
    #expect(Tapped(["data": "one"]).mark == Tapped(["data": "one"]).mark)
    #expect(Tapped(["data": "one"]).mark != Tapped(["data": "two"]).mark)
    #expect(Tapped(["data": "one"]).mark?.contains("one") == false)
    #expect(Tapped(nil).mark == nil)
  }

  @Test(.enabled(if: ProcessInfo.processInfo.environment["READING"] != nil))
  func howLongALookTakes() throws {
    var book = try JSONSerialization.jsonObject(with: book()) as? [String: Any] ?? [:]
    let night = try JSONSerialization.jsonObject(
      with: JSONEncoder().encode(
        NightRecord(
          night: Night(year: 2026, month: 12, day: 1),
          planned: Span(lock: Date(), unlock: Date() + 9), start: .onTime, end: .onTime,
          unlocks: 2, version: 4, unlockedAt: [Date(), Date()])))
    var value = book["value"] as? [String: Any] ?? [:]
    value["nights"] = Array(repeating: night, count: 40)
    book["value"] = value
    let folder = Folder(try JSONSerialization.data(withJSONObject: book))
    for last in [nil, LastBook(WayOutUsed())] {
      let lock = here(folder, last)
      _ = lock.notes()
      let one = ContinuousClock().measure {
        for _ in 0..<200 {
          _ = (lock.usual(), lock.rules(), lock.daytime(), lock.nights(), lock.places())
          _ = lock.status(at: Date())
        }
      }
      let two = ContinuousClock().measure {
        for _ in 0..<200 { _ = (lock.notes(), lock.status(at: Date())) }
      }
      print(
        "READING", last == nil ? "decoding" : "keeping", "asked for each", one / 200, "together",
        two / 200)
    }
  }
}
