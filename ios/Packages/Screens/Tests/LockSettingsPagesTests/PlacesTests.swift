import Foundation
import Pages
import Promises
import Testing

@testable import LockSettingsPages

@Suite struct OnlyAtHomeTests {
  static func now(on: Bool, access: PlaceAccess, hasHome: Bool = true) -> Snapshot {
    var now = SettingsTests.at(18, 20)
    now.rules.onlyAtHome = on
    now.own[.placeAccess] = access
    now.hasHome = hasHome
    return now
  }

  static func page(_ now: Snapshot) -> Page {
    LockSettings.page(.onlyAtHome, LockSettings.start(.onlyAtHome, now), now)
  }

  @Test func itSaysWhatIsReadBeforeAskingAndAsksOnlyOnATap() {
    let now = Self.now(on: false, access: .notAsked, hasHome: false)
    let page = Self.page(now)
    #expect(page.main?.id == "set-home")
    #expect(page.others.map(\.id) == ["not-now"])
    var state = LockSettings.State()
    let steps = LockSettings.tap(.tap("set-home"), on: .onlyAtHome, &state, now)
    #expect(steps == [.ask(.location)])
  }

  @Test(arguments: [PlaceAccess.refused, .whileOpen])
  func anyoneWhoHasItOnSeesSoAndCanTurnItOff(_ access: PlaceAccess) {
    let page = Self.page(Self.now(on: true, access: access))
    #expect(page.main?.id == "settings")
    #expect(page.others.map(\.id) == ["home-off"])
  }

  @Test func withNoHomeItCanBeSet() {
    let page = Self.page(Self.now(on: true, access: .always, hasHome: false))
    #expect(page.main?.id == "set-home")
  }

  /// Precise location off: waiting by a window never helps.
  @Test func aFailedTryWithoutFullAccessSaysWhatIsNeeded() {
    let now = Self.now(on: false, access: .whileOpen, hasHome: false)
    var state = LockSettings.State()
    _ = LockSettings.tap(.failed(.fade), on: .onlyAtHome, &state, now)
    let page = LockSettings.page(.onlyAtHome, state, now)
    let words = LockSettingsWords()
    #expect(page.parts.contains(.words(words.needsAlways)))
    #expect(!page.parts.contains(.note(words.couldNotTell)))
  }

  @Test func nothingChangesWhileAppsAreLocked() {
    var now = SettingsTests.locked()
    now.rules.onlyAtHome = true
    let page = Self.page(now)
    #expect(page.main == nil && page.others.isEmpty)
  }
}
