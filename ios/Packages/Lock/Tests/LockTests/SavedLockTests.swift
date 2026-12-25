import Foundation
import Testing

@testable import Lock

/// What the lock keeps between wakes, by itself: the names in the file stay, everything comes back,
/// and a part that can't be read costs only itself.
struct SavedLockTests {
  static func full() -> SavedLock {
    let now = date(2026, 11, 17, 23)
    let anchor = ClockAnchor(bootID: "boot", offset: 12)
    var s = setUp()
    s.places.append(libraryPlace)
    s.blocks.append(studyBlock())
    s.location = .scheduleOnly
    s.pending = [BlockID("sleep"): .save(sleepBlock()), BlockID("study"): .delete]
    s.pendingPlaces = [homePlace.id: homePlace]
    s.door = Door(waitEndsAt: now)
    s.doorAskedAt = now
    s.doorAskedFor = BlockID("sleep")
    s.nightSupply.spent = 2
    s.setupFinishedAt = date(2026, 11, 10, 12)
    s.screenTimeAllowed = true
    s.offs = [DuskOff(since: now, until: nil)]
    s.runtime.active = [BlockID("sleep"): date(2026, 11, 18, 7)]
    s.runtime.lastEnd = [BlockID("sleep"): date(2026, 11, 17, 7)]
    s.runtime.clockAnchor = anchor
    s.runtime.scheduledWindows = [usual]
    s.runtime.scheduledDoor = now
    s.runtime.clockJump = ClockJump(from: anchor, to: now)
    s.runtime.alwaysSince = now
    return s
  }

  @Test func everyFieldComesBack() throws {
    let data = try LockJSON.encoder.encode(Self.full())
    #expect(try LockJSON.decoder.decode(SavedLock.self, from: data) == Self.full())
  }

  @Test func theNamesInTheFileStay() throws {
    let data = try LockJSON.encoder.encode(Self.full())
    let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(
      Set(json.keys) == [
        "blocks", "door", "doorAskedAt", "doorAskedFor", "location", "offs", "pending",
        "pendingPlaces", "places", "presence", "runtime", "screenTimeAllowed", "setupFinishedAt",
        "supplies",
      ])
    let runtime = try #require(json["runtime"] as? [String: Any])
    #expect(
      Set(runtime.keys) == [
        "active", "alwaysSince", "clockAnchor", "clockJump", "lastEnd", "scheduledDoor",
        "scheduledWindows",
      ])
  }

  @Test func anEmptyFileIsANewLock() throws {
    #expect(try LockJSON.decoder.decode(SavedLock.self, from: Data("{}".utf8)) == SavedLock())
  }

  @Test func aPartThatCantBeReadCostsOnlyItself() throws {
    let data = try LockJSON.encoder.encode(Self.full())
    var json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    json["door"] = "tomorrow"
    json["somethingNew"] = 1
    let back = try LockJSON.decoder.decode(
      SavedLock.self, from: try JSONSerialization.data(withJSONObject: json))
    var expected = Self.full()
    expected.door = nil
    #expect(back == expected)
  }
}
