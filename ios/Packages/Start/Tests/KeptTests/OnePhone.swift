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

/// A phone's folders, and the app opened on them with everyone who keeps something for the pages.
@MainActor struct OnePhone {
  let files: FilesOnly
  var folders: Folders { files.folders }

  init(_ disk: LockedDisk = LockedDisk()) throws {
    let shared = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    files = FilesOnly(Folders(shared: shared), disk)
    try #require(folders.prepare())
  }
  private init(_ files: FilesOnly) { self.files = files }

  /// The same phone, once iPhone has closed the app.
  func closed() -> Self { Self(FilesOnly(files.folders, files.disk)) }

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
    let choices = NightChoices(kept: folders.kept, files: files.files)
    let voice = VoiceKeeper(choices) { topic in
      Speaker(
        Mute(), topic: topic, calendar: { .current }, now: { Made.date },
        sleep: { _ in try? await Task.sleep(for: .seconds(60)) }, alarm: { _ in nil },
        random: { 7 })
    }
    let own: [any HostedPart] = [
      HelpKeeper(choices), voice, SetupKeeper(kept: folders.kept, files: files.files),
      HealthKeeper(kept: folders.kept, files: files.files), LockFeelKeeper(),
    ]
    return AppHost(
      Starter(files), phone: NoAnswers(),
      keepers: own + PartContext(kept: folders.kept, files: files.files).found, sky: .toronto,
      clock: { Made.date }, calendar: { Calendar(identifier: .gregorian) })
  }

  func opened() async -> AppHost {
    let host = host()
    await host.refresh()
    return host
  }
}

/// A phone with folders, and with nothing else that starts.
final class FilesOnly: StartingPhone, ErasingPhone {
  let folders: Folders
  let gates: Gates
  let disk: LockedDisk
  var files: KeptFiles { KeptFiles(disk: disk) { [gates] in gates.now.waiting } }
  /// Just before the files go and just after.
  let meanwhile = Mutex<@Sendable () async -> Void>({})

  init(_ folders: Folders, _ disk: LockedDisk) {
    self.folders = folders
    self.disk = disk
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
  func openAnyway(at now: Date, in calendar: Calendar) async -> Date? { nil }
  func readAgain() async {}
  func settings() async -> SettingsCopy? { nil }
  func keepSettings(of lock: any LockPart) async {}
  func keepNights(of lock: any LockPart, at now: Date, in calendar: Calendar) async {}
  func isLost() async -> Bool { false }
  func saveWhatWaits() async { gates.now.waiting.tryAgain() }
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

/// The phone's disk. Locked, what's there can't be opened, and new files can be made.
final class LockedDisk: Disk {
  let isLocked = Mutex(false)
  private let phone = PhoneDisk()

  func look(at url: URL) -> OnDisk {
    let found = phone.look(at: url)
    return found != .nothing && isLocked.withLock { $0 } ? .shut : found
  }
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
