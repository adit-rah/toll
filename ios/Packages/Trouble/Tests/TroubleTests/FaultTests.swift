import Foundation
import Promises
import Testing

@testable import Trouble

private let calendar: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = .gmt
  return calendar
}()

@Suite struct TellingTests {
  private func unsaved(for seconds: TimeInterval, tries: Int = 2) -> Fault {
    Fault(
      .notSaved, file: "plan.json", since: now - seconds, last: now, times: tries)
  }
  private let lost = Fault(.lost, file: "messages.json", since: now, last: now)
  private func next(_ faults: [Fault], _ told: Told = .init(), night: Bool = false) -> Snag.What? {
    told.next(of: faults, at: now, in: calendar, isNight: night)?.what
  }

  @Test func oneFailedSaveSaysNothing() {
    #expect(next([unsaved(for: 0, tries: 1)]) == nil)
    #expect(next([unsaved(for: 30, tries: 9)]) == nil)
    #expect(next([unsaved(for: 600, tries: 1)]) == nil)
    #expect(next([]) == nil)
  }

  @Test func oneThatLastsIsTold() {
    #expect(next([unsaved(for: 60)]) == .notSaved)
    #expect(next([unsaved(for: 60), lost]) == .lost)
  }

  @Test func oneCrashSaysNothingAndTwoDo() {
    var crash = Fault(.crashed, since: now, last: now)
    #expect(next([crash]) == nil)
    crash.times = 2
    #expect(next([crash]) == .crashed)
  }

  /// The bare page has said it already.
  @Test(arguments: [Snag.What.didntOpen, .cantRead]) func whatHasItsOwnPageGetsNoCard(
    _ what: Snag.What
  ) {
    #expect(next([Fault(what, since: now - 600, last: now, times: 9)]) == nil)
  }

  @Test func atNightItWaits() {
    #expect(next([unsaved(for: 600), lost], night: true) == nil)
  }

  @Test func neverTwiceADayForOneFault() {
    var told = Told()
    told.heard([unsaved(for: 60)], at: now)
    #expect(next([unsaved(for: 600)], told) == nil)
    // Another file is another fault.
    #expect(next([unsaved(for: 600), lost], told) == .lost)
    let later = told.next(of: [unsaved(for: 600)], at: now + 86_400, in: calendar, isNight: false)
    #expect(later?.what == .notSaved)
  }

  /// One card a time, and closing it brings up no second one.
  @Test func closingTheCardIsForAllThatIsWrong() {
    var told = Told()
    told.heard([unsaved(for: 60), lost], at: now)
    #expect(next([unsaved(for: 60), lost], told) == nil)
  }

  /// iPhone keeps its note of an old crash for as long as it likes.
  @Test func onlyANewCrashBringsTheCardBack() {
    let day: TimeInterval = 86_400
    let old = Fault(.crashed, since: now - day, last: now - 60, times: 2)
    var told = Told()
    told.heard([old], at: now)
    func next(_ fault: Fault, in days: Double) -> Snag.What? {
      told.next(of: [fault], at: now + days * day, in: calendar, isNight: false)?.what
    }
    #expect(next(old, in: 1) == nil)
    var again = old
    (again.last, again.times) = (now + day / 2, 3)
    #expect(next(again, in: 1) == .crashed)
    // Only one card a day all the same.
    again.last = now + 60
    #expect(next(again, in: 0) == nil)
    // Another fault's card, long after, forgets the rest and not this.
    told.heard([lost], at: now + 30 * day)
    #expect(next(old, in: 40) == nil)
  }

  @Test func whatWasToldLongAgoIsForgotten() {
    var told = Told()
    told.heard([lost], at: now - 30 * 86_400)
    told.heard([unsaved(for: 60)], at: now)
    var fresh = Told()
    fresh.heard([unsaved(for: 60)], at: now)
    #expect(told == fresh)
  }
}

/// Tries to get everything into a report that may never be in one.
@Suite struct SmugglingTests {
  private static let secrets = [
    "Quill", "+1 416 555 0100", "Instagram", "com.burbn.instagram", "11:00 pm", "23:00",
    "2026-12-25T23:00:00Z", "I wake up gasping", "43.6532, -79.3832", "Home, 12 Elm Street",
    "/private/var/mobile/Containers/Shared/AppGroup/1B2C/kept/plan.json", "Quill's iPhone",
    #"{"answers":{"health":"yes"}}"#,
  ]
  private static let known: Set = ["plan.json", "messages.json"]

  private func said(_ snag: Snag) -> String {
    let events = snag.events.flatMap { ["\($0.what)", $0.file ?? "", $0.error ?? ""] }
    return
      ([snag.app, snag.iOS, snag.phone] + events + snag.files.map(\.name) + snag.frames)
      .joined(separator: "\n")
  }

  @Test(arguments: secrets) func nothingPrivateGetsIn(_ secret: String) throws {
    let around = [
      secret, "NSCocoaErrorDomain 640 \(secret)", "\(secret) 640", "Toll + 1 \(secret)",
    ]
    for text in around {
      let snag = try #require(
        Snag.report(
          [Fault(.notSaved, file: text, error: text, since: now, last: now)],
          files: [.init(name: text, bytes: 10)], frames: [text], known: Self.known, app: text,
          iOS: text, phone: text))
      #expect(!said(snag).contains(secret))
      #expect(snag.files.isEmpty && snag.frames.isEmpty)
      #expect(snag.events.allSatisfy { $0.file == nil && $0.error == nil })
    }
  }

  @Test func whatMayBeInItIs() throws {
    let snag = try #require(
      Snag.report(
        [
          Fault(
            .notSaved, file: "plan.json", error: "NSPOSIXErrorDomain 28", since: now, last: now,
            times: 3)
        ], files: [.init(name: "plan.json", bytes: 4_321), .init(name: "messages.json", bytes: 0)],
        frames: ["Toll + 81240", "libswiftCore.dylib + 12"], known: Self.known, app: "1.0.39 (42)",
        iOS: "26.5", phone: "iPhone18,1"))
    #expect(snag.app == "1.0.39 (42)" && snag.iOS == "26.5" && snag.phone == "iPhone18,1")
    #expect(snag.events.map(\.error) == ["NSPOSIXErrorDomain 28"])
    #expect(snag.events.map(\.file) == ["plan.json"] && snag.events.map(\.times) == [3])
    // Not to the byte: that could say how much someone has written.
    #expect(snag.files.map(\.bytes) == [0, 5_000])
    #expect(snag.frames.count == 2)
  }

  @Test func withNothingWrongThereIsNoReport() {
    #expect(
      Snag.report(
        [], files: [.init(name: "plan.json", bytes: 1)], frames: ["Toll + 1"], known: Self.known,
        app: "1", iOS: "26", phone: "iPhone1,1") == nil)
  }
}

@Suite struct CrashFramesTests {
  private func tree(_ depth: Int) -> String {
    let next = depth > 1 ? #","subFrames":[\#(tree(depth - 1))]"# : ""
    return
      #"{"binaryName":"Toll","address":99,"binaryUUID":"X","offsetIntoBinaryTextSegment":\#(depth)\#(next)}"#
  }

  @Test func onlyTheThreadThatStoppedAndOnlyItsTop() {
    let json = """
      {"callStackPerThread":true,"callStacks":[
      {"threadAttributed":false,"callStackRootFrames":[\(tree(2))]},
      {"threadAttributed":true,"callStackRootFrames":[\(tree(9))]}]}
      """
    let top = CrashFrames.top(of: Data(json.utf8))
    #expect(top == (4...9).reversed().map { "Toll + \($0)" })
    #expect(top.allSatisfy(Snag.isFrame))
  }

  @Test(arguments: ["", "{}", "[]", #"{"callStacks":[]}"#, #"{"callStacks":7}"#])
  func anotherShapeGivesNothing(_ json: String) {
    #expect(CrashFrames.top(of: Data(json.utf8)).isEmpty)
  }
}
