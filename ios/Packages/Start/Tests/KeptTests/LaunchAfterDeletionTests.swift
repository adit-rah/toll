import CantSleepPages
import EarlierFiles
import Foundation
import Keeping
import Promises
import Start
import StartKeepers
import Synchronization
import Testing
import Voice

@testable import SavedFiles
@testable import StartDevice

/// "Delete everything" that iPhone cut off, and the next opening, which finishes it. Whoever keeps
/// something for the pages is made before that, over files that are still there.
@MainActor struct LaunchAfterDeletionTests {
  enum Way: CaseIterable { case atTheNextOpening, whileItsOpen }

  @Test(.timeLimit(.minutes(2)), arguments: Way.allCases)
  func itIsLikeANewPhone(_ way: Way) async throws {
    let (new, old, used) = (try OnePhone(), try OnePhone(), try OnePhone())
    defer { for phone in [new, old, used] { phone.remove() } }
    try old.fill()
    try used.fill()
    try used.fillWhatWaits()
    if way == .atTheNextOpening { try used.cutOffADeletion() }

    // What there is to see on a phone with those files, and not on a new one.
    let nothing = await new.opened().snapshot()
    let before = Fields.flat(await old.opened().snapshot().own)
      .filter { Fields.flat(nothing.own)[$0.key] != $0.value }
    #expect(before.count >= 8, "\(before.keys.sorted())")

    var seen: [Snapshot] = []
    let host = used.host()
    if way == .whileItsOpen { await host.refresh() }
    used.files.meanwhile.withLock { $0 = { await MainActor.run { seen.append(host.snapshot()) } } }
    if way == .atTheNextOpening {
      seen.append(host.snapshot())
      await host.refresh()
    } else {
      _ = await host.carryOut(.send(.lock(.deleteEverything)))
    }
    #expect(seen.count > 1)
    let after = host.snapshot()
    #expect(Fields.flat(after.own) == Fields.flat(nothing.own))
    #expect(after.facts == nothing.facts)
    // The answers they had just now may show until the files are going, and never at an opening.
    if way == .atTheNextOpening {
      for snapshot in seen {
        // A file nobody may read yet counts as asked, which is all there is to see of that one.
        let shown = Fields.flat(snapshot.own)
          .filter { before[$0.key] == $0.value && $0.key != ".held.health" }
        #expect(shown.isEmpty, "\(shown.keys.sorted())")
      }
    }

    // The next taps bring nothing back with them.
    #expect(try used.kept() == [:])
    let fresh = new.host()
    await fresh.refresh()
    for host in [host, fresh] { try await tap(host) }
    let kept = try used.kept()
    #expect(try kept == new.kept())
    #expect(kept.count > 2)
  }

  /// Only a reminder was left, and what's there now was set up since.
  @Test func leftoversKeepNobodyFromTheirFiles() async throws {
    let (old, used) = (try OnePhone(), try OnePhone())
    defer { for phone in [old, used] { phone.remove() } }
    try old.fill()
    try used.fill()
    try used.cutOffADeletion(left: [.notifications])
    let host = used.host()
    let first = host.snapshot().own
    #expect(Fields.flat(first) == Fields.flat(old.host().snapshot().own))
    await host.refresh()
    #expect(host.snapshot().own == first)
  }

  private func tap(_ host: AppHost) async throws {
    for command in [
      try OwnCommand("keptTimes", "lights"), try OwnCommand(VoiceCommand.part, VoiceCommand.play),
      try OwnCommand("leaving", Made.leaving),
    ] {
      _ = await host.carryOut(.send(.own(command)))
    }
  }
}

/// A phone's folders, and the app opened on them with everyone who keeps something for the pages.
@MainActor private struct OnePhone {
  let files: FilesOnly
  private var folders: Folders { files.folders }

  init() throws {
    let shared = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    files = FilesOnly(Folders(shared: shared))
    try #require(folders.prepare())
  }

  func remove() { try? FileManager.default.removeItem(at: folders.shared) }

  /// Every file there may be, but for the lock's own and what deleting itself notes.
  func fill() throws {
    let filled = try NothingForgottenTests.filled()
    let waiting = Set(Saved.all.compactMap(\.waiting?.file.id))
    for saved in Saved.all where !waiting.contains(saved.file.id) {
      guard saved.place.isFile, saved.file.id != "erasing.json",
        saved.file.id != "erasing-ready.json", let folder = folders.folder(for: saved.place),
        let value = filled[saved.file.id]?.first
      else { continue }
      try value.written().data().write(to: folder.appending(path: saved.file.id))
    }
    // Not the one that's on by itself.
    NightChoices(kept: folders.kept).keep(topic: .trains)
  }

  /// What couldn't be saved then, and would be tried again.
  func fillWhatWaits() throws {
    for row in Saved.all.compactMap(\.waiting) {
      guard let folder = folders.folder(for: row.place),
        let store = SavedStore<WaitingSave>(row, in: folder)
      else { continue }
      try #require(store.write(Made.waiting) == .saved)
    }
  }

  func cutOffADeletion(left: [Erased] = Erased.allCases) throws {
    var note = EraseNote(asked: Made.date, left: left)
    if left != Erased.allCases {
      note.names = Dictionary(uniqueKeysWithValues: left.map { ($0.rawValue, ["one"]) })
    }
    let store = try #require(SavedStore<EraseNote>(.erasing, in: folders.shared))
    try #require(store.write(note) == .saved)
  }

  func kept() throws -> [String: Tree] {
    try FileManager.default.contentsOfDirectory(atPath: folders.kept.path).reduce(into: [:]) {
      $0[$1] = try Tree(Data(contentsOf: folders.kept.appending(path: $1)))
    }
  }

  /// As the app makes them, and nothing has started yet.
  func host() -> AppHost {
    let gates = files.gates
    let choices = NightChoices(kept: folders.kept, files: gates.files)
    let voice = VoiceKeeper(choices) { topic in
      Speaker(
        Mute(), topic: topic, calendar: { .current }, now: { Made.date },
        sleep: { _ in try? await Task.sleep(for: .seconds(60)) }, alarm: { _ in nil },
        random: { 7 })
    }
    let own: [any HostedPart] = [
      HelpKeeper(choices), voice, SetupKeeper(kept: folders.kept, files: gates.files),
      HealthKeeper(kept: folders.kept, files: gates.files), LockFeelKeeper(),
    ]
    return AppHost(
      Starter(files), phone: NoAnswers(),
      keepers: own + PartContext(kept: folders.kept, files: gates.files).found, sky: .toronto,
      clock: { Made.date }, calendar: { Calendar(identifier: .gregorian) })
  }

  func opened() async -> AppHost {
    let host = host()
    await host.refresh()
    return host
  }
}

/// A phone with folders, and with nothing else that starts.
private final class FilesOnly: StartingPhone, ErasingPhone {
  let folders: Folders
  let gates: Gates
  /// Just before the files go and just after.
  let meanwhile = Mutex<@Sendable () async -> Void>({})

  init(_ folders: Folders) {
    self.folders = folders
    gates = Gates { DeleteEverything.isUnfinished(in: folders.shared) }
  }

  private var deletion: DeleteEverything? { DeleteEverything(phone: self, shared: folders.shared) }
  func prepareFolders() async -> Bool { folders.prepare() }
  func finishDeletion(at now: Date) async -> EraseResult? {
    await gates.deleting { await deletion?.goOn(at: now) }
  }
  func deleteEverything(at now: Date) async -> EraseResult? {
    await gates.deleting { await deletion?.start(at: now) }
  }
  func letGo() async { gates.shut() }

  func erase(_ what: Erased) async -> Bool {
    guard what == .files else { return true }
    let meanwhile = meanwhile.withLock { $0 }
    await meanwhile()
    let isGone = folders.erase()
    await meanwhile()
    return isGone
  }
  func names(of what: Erased) async -> [String]? { ["one"] }
  func erase(_ what: Erased, named: [String]) async -> Bool { true }
  func lookAgain() async -> Set<Erased> { [] }
  func deleteBoxes() async -> [String: BoxAnswer]? { [:] }
  func goOnClosing() async -> [String: BoxAnswer]? { [:] }

  func lock() async -> LockSeat? { nil }
  func openEverything() async {}
  func readAgain() async {}
  func settings() async -> SettingsCopy? { nil }
  func keepSettings(of lock: any LockPart) async {}
  func keepNights(of lock: any LockPart, at now: Date, in calendar: Calendar) async {}
  func isLost() async -> Bool { false }
  func saveWhatWaits() async {}
  func setLost(_ isLost: Bool) async {}
  func readEarlierNights(in calendar: Calendar) async -> [NightRecord]? { nil }
  func readEarlier(in calendar: Calendar) async -> EarlierFolder.Found { .nothing }
  func stopEarlierPlaces() async {}
  func clearEarlier() async {}
  func plan(lock: any LockPart, keeps: Bool) async -> (any PlanPart)? { nil }
  func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? { nil }
  func friends() async -> FriendParts? { nil }
}

private final class Mute: Mouth {
  var isAloud: Bool { true }
  func open() -> Bool { true }
  func say(_ word: String, loudness: Float) async {}
  func pause() {}
  func close() {}
}

private struct NoAnswers: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}
