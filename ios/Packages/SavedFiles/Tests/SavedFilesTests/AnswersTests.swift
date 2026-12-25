import Foundation
import Testing

@testable import SavedFiles

struct AnswersTests {
  /// Shaped as setup's own, in the first version.
  private struct Setup: Codable, Sendable, Equatable {
    var page = "setup"
    var keepsUp: [String] = []
    var finished = false
  }
  /// The same after an update that asks one thing more.
  private struct LaterSetup: Codable, Sendable, Equatable {
    var page = "setup"
    var keepsUp: [String] = []
    var finished = false
    var coffee: Bool?
  }
  private struct Asked: Codable, Sendable, Equatable { var askedSigns = false }

  private static let kept = URL(filePath: "/shared/kept")
  private static let path = "/shared/kept/setup.json"
  private static let half = Setup(page: "setup.times", keepsUp: ["losesTrack"])

  private func file(_ disk: PretendDisk) throws -> AnswersFile<Setup> {
    try #require(AnswersFile(.setup, kept: Self.kept, disk: disk))
  }

  @Test func setupGoesOnWhereItWas() throws {
    let disk = PretendDisk()
    #expect(try file(disk).read() == .none)
    #expect(try file(disk).keep(Self.half))
    #expect(try file(disk).read() == .kept(Self.half))
    let steps = disk.steps
    #expect(try file(disk).keep(Self.half) && disk.steps == steps)
  }

  @Test func setupGoesOnAfterAnUpdate() throws {
    let disk = PretendDisk()
    disk.put(
      #"{"schema":1,"value":{"finished":false,"keepsUp":["losesTrack"],"page":"setup.times"}}"#,
      at: Self.path)
    let later = try #require(AnswersFile<LaterSetup>(.setup, kept: Self.kept, disk: disk))
    #expect(later.read() == .kept(LaterSetup(page: "setup.times", keepsUp: ["losesTrack"])))
  }

  /// The app dies at any step of writing: it's the answer before or the new one.
  @Test func stoppedAnywhereNoAnswerIsLost() throws {
    let new = Setup(page: "setup.apps", keepsUp: ["losesTrack"])
    var wrote = false
    for step in 1...6 {
      let disk = PretendDisk()
      try file(disk).keep(Self.half)
      disk.set(.stopsAt(step))
      wrote = try file(disk).keep(new)
      disk.set(.none)
      let found = try file(disk).read()
      #expect(found == .kept(new) || (!wrote && found == .kept(Self.half)), "step \(step)")
    }
    #expect(wrote)
  }

  @Test(arguments: ["", "{\"schema\":1,\"val", "{\"schema\":9,\"value\":{}}", "[]"])
  func whatCantBeReadIsNeverNotAsked(text: String) throws {
    let disk = PretendDisk()
    disk.put(text, at: Self.path)
    #expect(try file(disk).read() == .unread)
    let isNewer = text.contains("9")
    #expect(try file(disk).keep(Self.half) == !isNewer)
    #expect(try file(disk).read() == (isNewer ? .unread : .kept(Self.half)))
    // What couldn't be read is still there.
    #expect(disk.files.values.contains { $0.data == Data(text.utf8) })
  }

  @Test func aLockedPhoneIsNotKnownAndNothingIsLost() throws {
    let disk = PretendDisk()
    try file(disk).keep(Self.half)
    disk.lock(true)
    #expect(try file(disk).read() == .unread)
    #expect(try !file(disk).keep(Setup()))
    disk.lock(false)
    #expect(try file(disk).read() == .kept(Self.half))
  }

  @Test func aFullPhoneKeepsTheAnswerBefore() throws {
    let disk = PretendDisk()
    try file(disk).keep(Self.half)
    disk.set(.full)
    #expect(try !file(disk).keep(Setup(finished: true)))
    #expect(try file(disk).read() == .kept(Self.half))
  }

  @Test func deletingEverythingTakesBoth() throws {
    let disk = DeleteTests.full()
    let health = try #require(AnswersFile<Asked>(.health, kept: Self.kept, disk: disk))
    #expect(health.keep(Asked(askedSigns: true)))
    #expect(try file(disk).keep(Self.half))
    #expect(DeleteTests.folders.erase(disk: disk))
    #expect(try file(disk).read() == .none && health.read() == .none)
  }

  /// The settings go in a backup, so nobody's answers can be kept there by mistake.
  @Test func onlyAFileThatStaysHereWillDo() {
    #expect(AnswersFile<Setup>(.settings, kept: Self.kept) == nil)
  }
}
