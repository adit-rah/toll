import Foundation
import Promises
import QuestionPages
import SavedFiles
import Synchronization
import Testing

@testable import Start
@testable import StartKeepers

@MainActor struct SavedKeeperTests {
  @Test func aListThatCantBeReadYetKeepsWhatItHad() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    let disk = ShutDisk()
    let context = PartContext(kept: folder, disk: disk)
    let first = KeptTimesKeeper(context)
    first.carryOut(try OwnCommand("keptTimes", "coffee"))
    first.carryOut(try OwnCommand("keptTimes", "lights"))

    disk.shut.withLock { $0 = true }
    let later = KeptTimesKeeper(context)
    let answer = try OwnCommand("keptTimes", "tasks")
    later.carryOut(answer)
    #expect(shown(later) == ["tasks"])

    disk.shut.withLock { $0 = false }
    #expect(shown(later) == ["coffee", "lights", "tasks"])
    #expect(shown(KeptTimesKeeper(context)) == ["coffee", "lights", "tasks"])
  }

  private func shown(_ keeper: KeptTimesKeeper) -> [String]? {
    var own = OwnState()
    keeper.write(into: &own)
    return own[OwnKey<[String]>("keptTimes")]
  }
}

/// The phone's disk, which can stop opening what's on it.
private final class ShutDisk: Disk {
  let shut = Mutex(false)
  private let phone = PhoneDisk()

  func look(at url: URL) -> OnDisk { shut.withLock { $0 } ? .shut : phone.look(at: url) }
  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    try phone.put(data, at: url, opens: opens, inBackup: inBackup)
  }
  func move(_ url: URL, over other: URL) throws { try phone.move(url, over: other) }
  func copy(_ url: URL, to other: URL) throws { try phone.copy(url, to: other) }
  func changed(_ url: URL) -> Date? { phone.changed(url) }
  func remove(_ url: URL) throws { try phone.remove(url) }
  func names(in folder: URL) -> [String]? { phone.names(in: folder) }
  func keepOutOfBackup(_ url: URL) throws { try phone.keepOutOfBackup(url) }
  func make(folder: URL) throws { try phone.make(folder: folder) }
  func hold(_ url: URL, _ body: () -> Void) -> Bool { phone.hold(url, body) }
}

@MainActor struct EmptiedAndTrimmedTests {
  private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

  @Test func aCommandThatEmptiesTheValueIsKept() throws {
    defer { try? FileManager.default.removeItem(at: folder) }
    let context = PartContext(kept: folder)
    let keeper = Word(context)
    keeper.carryOut(try OwnCommand("word", "rough"))
    keeper.carryOut(try OwnCommand("word", ""))

    #expect(shown(keeper) == nil)
    #expect(shown(Word(context)) == nil)
  }

  @Test func onlyTheNewestKeptTimeOfEachLineStays() throws {
    let keeper = KeptTimesKeeper(PartContext(kept: nil))
    for name in ["coffee 840 1380", "lights 1320 1380", "coffee 900 1380"] {
      keeper.carryOut(try OwnCommand("keptTimes", name))
    }
    var own = OwnState()
    keeper.write(into: &own)
    #expect(own[OwnKey<[String]>("keptTimes")] == ["lights 1320 1380", "coffee 900 1380"])
  }

  @Test func whenSomeoneLeavesHomeReachesTheMessages() async throws {
    let keeper = LeavingKeeper(PartContext(kept: nil))
    var leaving = LeavingKept()
    leaving.weekday = TimeOfDay(8, 15)
    keeper.carryOut(try OwnCommand("leaving", leaving))
    let host = AppHost(
      Starter(PretendStart(Phone())), phone: Silent(), keepers: [keeper], sky: .toronto,
      clock: { .distantPast }, calendar: { .current })
    let snapshot = host.snapshot()
    #expect(
      snapshot.facts.value(FactKey<TimeOfDay>("leaves.weekday"), at: snapshot.now)
        == TimeOfDay(8, 15))
  }

  private func shown(_ keeper: Word) -> String? {
    var own = OwnState()
    keeper.write(into: &own)
    return own[OwnKey<String>("word")]
  }
}

/// A part whose value an empty word takes away.
private final class Word: SavedKeeper<String> {
  init(_ context: PartContext) {
    super.init("word", in: .sunday, context) { own, command in
      guard let word = command.read(as: String.self, for: "word") else { return false }
      own[OwnKey<String>("word")] = word.isEmpty ? nil : word
      return true
    }
  }
}

private struct Silent: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}
