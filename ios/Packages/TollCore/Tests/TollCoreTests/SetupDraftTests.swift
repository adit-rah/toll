import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D133: setup's choices survive the app being closed, and come back only as far as still holds.
struct SetupDraftTests {
  func freshFile() -> SetupDraftFile {
    SetupDraftFile(
      url: FileManager.default.temporaryDirectory.appending(path: "draft-\(UUID().uuidString)")
        .appending(path: "setup-draft.json"))
  }

  func draft(_ step: SetupDraft.Step = .blocklist, estimate: SleepEstimate? = nil) -> SetupDraft {
    SetupDraft(
      step: step, asleep: ClockTime(hour: 23, minute: 20), wake: ClockTime(hour: 7, minute: 10),
      weekendsDiffer: true, weekendAsleep: ClockTime(hour: 0, minute: 30),
      weekendWake: ClockTime(hour: 9), before: Fit.Buffer(start: 30, target: 60),
      after: Fit.Buffer(start: 0, target: 30), health: estimate != nil, estimate: estimate,
      apps: Data([1, 2, 3]))
  }

  @Test func aDraftComesBackAsItWasSaved() {
    let file = freshFile()
    #expect(file.load() == nil)
    let estimate = SleepEstimate(
      nights: 21,
      usual: .init(asleep: ClockTime(hour: 23, minute: 20), wake: ClockTime(hour: 7, minute: 10)),
      weekends: .init(asleep: ClockTime(hour: 0, minute: 30), wake: ClockTime(hour: 9)))
    let saved = draft(.around, estimate: estimate)
    file.save(saved)
    #expect(file.load() == saved)
    let plain = draft(.ready)
    file.save(plain)
    #expect(file.load() == plain)
    file.clear()
    #expect(file.load() == nil)
  }

  /// A draft that can't be read is removed, and setup starts at Welcome as it did before D133.
  @Test func anUnreadableDraftIsDropped() throws {
    let file = freshFile()
    try FileManager.default.createDirectory(
      at: file.url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(#"{"step":"somewhereNew","asleep":"23:00"}"#.utf8).write(to: file.url)
    #expect(file.load() == nil)
    #expect(!FileManager.default.fileExists(atPath: file.url.path()))
  }

  @Test func theWayBackStopsWhereItNoLongerHolds() {
    // Home's answer isn't kept (D153), so the way back ends on the home step.
    let all = SetupDraft.Step.allCases.filter { $0 != .ready }
    #expect(draft(.ready).path(hoursValid: true, screenTime: true, appsChosen: true) == all)
    #expect(
      draft(.fit).path(hoursValid: true, screenTime: false, appsChosen: false) == [.fit])
    // Screen Time turned off in iOS Settings meanwhile: back to its step.
    #expect(
      draft(.ready).path(hoursValid: true, screenTime: false, appsChosen: true)
        == [.fit, .sleep, .around, .screenTime])
    // Apps that can't be read back: back to the apps.
    #expect(
      draft(.ready).path(hoursValid: true, screenTime: true, appsChosen: false)
        == [.fit, .sleep, .around, .screenTime, .blocklist])
    // Not yet at the apps, nothing to cut.
    #expect(
      draft(.around).path(hoursValid: true, screenTime: false, appsChosen: false)
        == [.fit, .sleep, .around])
    #expect(
      draft(.ready).path(hoursValid: false, screenTime: true, appsChosen: true) == [.fit, .sleep])
  }
}
