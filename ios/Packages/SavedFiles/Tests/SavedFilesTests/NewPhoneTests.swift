import EarlierFiles
import Foundation
import Promises
import StandIns
import Synchronization
import Testing

@testable import SavedFiles

struct NewPhoneTests {
  /// The Keychain of one phone.
  final class Shelf: Sendable {
    let item = Mutex<KeychainLook>(.nothing)
    var mark: PhoneMark {
      PhoneMark(
        look: { self.item.withLock { $0 } },
        keep: { new in
          self.item.withLock { item in
            guard item == .nothing else { return false }
            item = .found(new)
            return true
          }
        })
    }
  }

  @Test func theSamePhoneKeepsItsMark() {
    let shelf = Shelf()
    #expect(shelf.mark.current(new: "a") == "a")
    #expect(shelf.mark.current(new: "b") == "a")
  }

  @Test func anotherPhoneHasAnotherMark() {
    let old = Shelf().mark.current(new: "a")
    let new = Shelf().mark.current(new: "b")
    #expect(PhoneMark.isAnotherPhone(written: old, now: new))
    #expect(!PhoneMark.isAnotherPhone(written: old, now: old))
  }

  @Test func aKeychainThatDoesntAnswerForgetsNothing() {
    let shelf = Shelf()
    shelf.item.withLock { $0 = .shut }
    #expect(shelf.mark.current(new: "b") == nil)
    #expect(!PhoneMark.isAnotherPhone(written: "a", now: nil))
    #expect(!PhoneMark.isAnotherPhone(written: nil, now: "b"))
  }

  @Test func twoProgramsAgreeOnOneMark() {
    // Nothing there at the first look, and somebody else's at the second.
    let looks = Mutex([KeychainLook.nothing, .found("theirs")])
    let mark = PhoneMark(
      look: { looks.withLock { $0.removeFirst() } }, keep: { _ in false })
    #expect(mark.current(new: "ours") == "theirs")
  }

  @Test func theAppsAreOnlyAskedAgainWhenNothingSaysItsTheSamePhone() {
    func isAsked(_ setUp: KeychainLook, _ timers: Bool = false, _ shut: Bool = false) -> Bool {
      EarlierPhone.needsAppsAgain(setUpHere: setUp, hasTimers: timers, holdsAppsShut: shut)
    }
    #expect(isAsked(.nothing))
    #expect(!isAsked(.found("1")) && !isAsked(.shut))
    #expect(!isAsked(.nothing, true) && !isAsked(.nothing, false, true))
  }

  static let place = SavedPlace(
    id: UUID(), name: "Library", latitude: 51.52, longitude: -0.13, meters: 150)

  @Test func aNewPhoneStartsWithTheSameTimes() async throws {
    let lock = StandInLock(People.losesTrack)
    let atPlace = DaytimeLock(
      id: UUID(), name: "Study", weekdays: [2], from: TimeOfDay(9), to: TimeOfDay(12),
      place: Self.place.id)
    let anywhere = DaytimeLock(
      id: UUID(), name: "Work", weekdays: [3], from: TimeOfDay(9), to: TimeOfDay(12))
    let copy = SettingsCopy(
      usual: lock.usual(), rules: NightRules(unlocksAWeek: 1, onlyAtHome: true),
      daytime: [atPlace, anywhere], phone: "a")
    let disk = PretendDisk()
    let file = try #require(SettingsFile(shared: DeleteTests.shared, disk: disk))
    #expect(file.keep(copy))
    let back = try #require(file.read())
    #expect(back == copy && back.needsHome)
    var kept = atPlace
    kept.place = nil
    kept.on = false
    #expect(
      back.commands == [
        .setUsual(try #require(lock.usual())),
        .setRules(NightRules(unlocksAWeek: 1, onlyAtHome: true)), .saveDaytime(kept),
        .saveDaytime(anywhere),
      ])
  }

  /// The new phone's lock isn't set up when it first says something.
  @Test func anEmptyLockDoesntEraseTheCopy() throws {
    let disk = PretendDisk()
    let file = try #require(SettingsFile(shared: DeleteTests.shared, disk: disk))
    let copy = SettingsCopy(of: StandInLock(People.losesTrack), phone: "a")
    file.keep(copy)
    let empty = SettingsCopy(usual: nil, rules: NightRules(), daytime: [], phone: "b")
    #expect(!file.keep(empty) && file.read() == copy)
  }

  /// Nothing about the phone's places, apps or nights is in what a backup holds.
  @Test func theCopyHoldsTimesAndRulesAlone() throws {
    let copy = SettingsCopy(of: StandInLock(People.losesTrack), phone: "a")
    let object = try #require(
      JSONSerialization.jsonObject(with: JSONEncoder().encode(copy)) as? [String: Any])
    #expect(Set(object.keys) == ["phone", "usual", "rules", "daytime"])
  }
}
