import EarlierFiles
import Foundation
import Keeping
import PostOffice
import Promises
import StandIns
import Synchronization
import Testing

@testable import SavedFiles
@testable import Start
@testable import StartDevice

/// One clock for every phone in a test. The friends part goes by the phone's own time zone.
final class Clock: Sendable {
  private let time: Mutex<Date>
  init(_ day: Int, _ hour: Int, _ minute: Int = 0) {
    time = Mutex(Self.at(day, hour, minute))
  }
  var now: Date { time.withLock { $0 } }
  func turn(to day: Int, _ hour: Int, _ minute: Int = 0) {
    time.withLock { $0 = Self.at(day, hour, minute) }
  }

  /// Long enough for an answer to a link, which is always held, to be given out.
  func answerArrives() { time.withLock { $0 += 16 * 60 } }

  /// In January 2027.
  static func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    Calendar.autoupdatingCurrent.date(
      from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))
      ?? .distantPast
  }
}

/// Holds whoever comes by, once it's told to.
final class Held: Sendable {
  private let waiting = Mutex<[CheckedContinuation<Void, Never>]?>(nil)

  func hold() { waiting.withLock { $0 = $0 ?? [] } }
  func letGo() {
    let all = waiting.withLock { held in
      defer { held = nil }
      return held ?? []
    }
    for one in all { one.resume() }
  }
  func pass() async {
    await withCheckedContinuation { one in
      let isFree = waiting.withLock { held in
        guard held != nil else { return true }
        held?.append(one)
        return false
      }
      if isFree { one.resume() }
    }
  }
}

/// An iPhone with the app's own friends, post office, files and deletion on it, wired as `PhoneStart`
/// does, which only builds for an iPhone. The lock, the plan and the messages are made up.
final class PhoneWithFriends: StartingPhone {
  let folders: Folders
  let gates: Gates
  /// What iCloud carries, and what stays here.
  let shared = MemorySafe()
  let own = MemorySafe()
  let office: FriendsOffice?
  let lockPart: StandInLock
  /// Reading the friends doesn't end until it's let go.
  let slowFriends = Held()
  private let person: Person

  init(_ wire: (any Wire)?, _ clock: Clock) {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    folders = Folders(shared: folder)
    gates = Gates { DeleteEverything.isUnfinished(in: folder) }
    var person = People.losesTrack
    person.timeZone = TimeZone.autoupdatingCurrent.identifier
    self.person = person
    lockPart = StandInLock(person)
    let (keys, own) = (shared, own)
    office = wire.flatMap { wire in
      URL(string: "https://example.invalid/w").map {
        FriendsOffice(wire: wire, keys: keys, own: own, links: $0, now: { clock.now })
      }
    }
  }

  deinit { try? FileManager.default.removeItem(at: folders.shared) }

  /// Every file there is, and everything in the Keychain.
  var files: [String] {
    let names = try? FileManager.default.subpathsOfDirectory(atPath: folders.shared.path)
    return (names ?? []).filter { $0.contains(".") }.sorted()
  }
  var items: [String] {
    (shared.names(startingWith: "") + own.names(startingWith: "")).sorted()
  }

  func prepareFolders() async -> Bool { folders.prepare() }
  func finishDeletion(at now: Date) async -> EraseResult? {
    await gates.deleting { await deletion(.seconds(2))?.goOn(at: now) }
  }
  func deleteEverything(at now: Date) async -> EraseResult? {
    await gates.deleting { await deletion(.seconds(2))?.start(at: now) }
  }
  private func deletion(_ time: Duration) -> DeleteEverything? {
    DeleteEverything(phone: Eraser(phone: self, time: time), shared: folders.shared)
  }
  func letGo() async {
    gates.shut()
    office?.letGo()
  }
  func friends() async -> FriendParts? {
    await slowFriends.pass()
    guard let office else { return NoFriendsYet.parts }
    let gate = gates.now
    return office.parts(
      kept: folders.kept, files: KeptFiles { gate.waiting }, door: gate.waiting.door)
  }

  func lock() async -> LockSeat? { .standIn(lockPart) }
  func plan(lock: any LockPart, keeps: Bool) async -> (any PlanPart)? { StandInPlan(person) }
  func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? {
    MessageParts(messages: StandInMessages(), outbox: StandInOutbox())
  }

  func openEverything() async {}
  func openAnyway(_ way: LockCommand, at now: Date, in calendar: Calendar) async -> Date? { nil }
  func readAgain() async {}
  func settings() async -> SettingsCopy? { nil }
  func keepSettings(of lock: any LockPart) async {}
  func keepNights(of lock: any LockPart, at now: Date, in calendar: Calendar) async {}
  func isLost() async -> Bool { false }
  func saveWhatWaits() async {}
  func setLost(_ isLost: Bool) async {}
  func readEarlierNights(in calendar: Calendar) async -> [NightRecord]? { [] }
  func readEarlier(in calendar: Calendar) async -> EarlierFolder.Found { .nothing }
  func stopEarlierPlaces() async {}
  func clearEarlier() async {}
}

/// Files and Keychain go by the app's own list. Nothing here is with iPhone.
private struct Eraser: ErasingPhone {
  let phone: PhoneWithFriends
  let time: Duration

  func erase(_ what: Erased) async -> Bool {
    switch what {
    case .files: phone.folders.erase()
    case .keychain: sweep { Saved.goes(from: $0) }
    default: true
    }
  }
  func names(of what: Erased) async -> [String]? { [] }
  func erase(_ what: Erased, named: [String]) async -> Bool { true }
  func lookAgain() async -> Set<Erased> {
    var left: Set<Erased> = []
    for what in [Erased.files, .keychain] where await !erase(what) { left.insert(what) }
    return left
  }
  func deleteBoxes() async -> [String: BoxAnswer]? {
    guard let office = phone.office else { return [:] }
    return forgetting(await office.deleteBoxes(within: time))
  }
  func goOnClosing() async -> [String: BoxAnswer]? {
    guard let office = phone.office else { return [:] }
    return forgetting(await office.goOnClosing(within: time))
  }
  private func forgetting(_ answers: [String: BoxAnswer]?) -> [String: BoxAnswer]? {
    if answers?.values.allSatisfy({ $0 == .closed }) == true {
      _ = sweep { Saved.goesOnceClosed(from: $0) }
    }
    return answers
  }

  private func sweep(_ goes: ([KeychainName]) -> Set<KeychainName>) -> Bool {
    func name(_ account: String, _ isSynced: Bool) -> KeychainName {
      KeychainName(service: Saved.postService, account: account, isSynced: isSynced)
    }
    let all =
      phone.shared.names(startingWith: "").map { name($0, true) }
      + phone.own.names(startingWith: "").map { name($0, false) }
    for item in goes(all) {
      guard let account = item.account else { return false }
      (item.isSynced ? phone.shared : phone.own).write(nil, to: account)
    }
    return true
  }
}
