import Foundation
import Keeping
import Promises
import Testing

@testable import Messages
@testable import PlanEngine
@testable import SavedFiles
@testable import StartDevice

/// What someone did while it couldn't be saved, in the app's own files.
struct WaitingTests {
  private func inFolder(_ use: (URL) throws -> Void) throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    try use(folder)
  }

  private let started: History = {
    var history = History()
    history.kinds = ["a": .init(shown: 1), "b": .init(shown: 1)]
    history.sent = [sent("one"), sent("two")]
    history.off = Set(Recipe.OffSwitch.allCases.prefix(1))
    return history
  }()

  private static func sent(_ id: String, answered: Bool = false) -> History.Sent {
    .init(
      id: id, at: Made.date, slot: Made.history.sent[0].slot, asks: true, answered: answered,
      settled: false)
  }

  /// A page turned something off. Meanwhile a notification was answered.
  @Test func messagesKeepBothSidesOfAChange() throws {
    var (mine, theirs) = (started, started)
    mine.kinds["a"]?.shown = 2
    mine.off = []
    mine.sent = [Self.sent("two"), Self.sent("three")]
    mine.skipsInARow = 3
    theirs.kinds["b"]?.done = 1
    theirs.sent = [Self.sent("one"), Self.sent("two", answered: true), Self.sent("four")]
    theirs.quietUntil = Made.later

    let both = try #require(put(started, mine, theirs))
    #expect(both.kinds["a"]?.shown == 2 && both.kinds["b"]?.done == 1)
    #expect(both.off.isEmpty && both.skipsInARow == 3 && both.quietUntil == Made.later)
    #expect(both.sent == [Self.sent("two", answered: true), Self.sent("four"), Self.sent("three")])
    // Once more changes nothing.
    #expect(put(started, mine, both) == both)
  }

  private func put(_ was: History?, _ now: History, _ there: History?) -> History? {
    Join.messages.joined(was, now, there)
  }

  /// A field somebody adds and forgets here would be lost, and only when saving fails.
  @Test func everyFieldOfTheMessagesIsPutBack() {
    #expect(put(History(), Made.history, History()) == Made.history)
    #expect(put(nil, Made.history, nil) == Made.history)
    #expect(put(Made.history, History(), Made.history) == History())
  }

  /// The phone was locked when the plan changed, and iPhone closed the app before it was unlocked.
  @Test func aPlanThatCouldntBeSavedIsThereNextTime() throws {
    try inFolder { folder in
      let plan = try #require(GatedPlan(kept: folder, gate: Gate()))
      #expect(plan.write(PlanContents()))
      // As the app leaves it when it can only write beside the file.
      let format = try #require(SavedStore(.plan, in: folder, format: Format<PlanContents>.plan))
      let waiting = WaitingSave(
        was: try format.data(of: PlanContents()), now: try format.data(of: PlanContents(Made.state))
      )
      let beside = try #require(SavedStore<WaitingSave>(.waitingPlan, in: folder))
      #expect(beside.write(waiting) == .saved)

      let next = try #require(GatedPlan(kept: folder, gate: Gate()))
      #expect(next.read() == .contents(PlanContents(Made.state), lost: []))
      let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
      #expect(names == ["plan.json"])
    }
  }

  /// "Delete everything" lets the parts go, and then erases. A change that waited goes with the rest.
  @Test func aDeletionTakesWhatWaited() throws {
    try inFolder { shared in
      let folders = Folders(shared: shared)
      let gate = Gate()
      #expect(folders.prepare())
      let plan = try #require(GatedPlan(kept: folders.kept, gate: gate))
      #expect(plan.write(PlanContents()))
      let beside = try #require(SavedStore<WaitingSave>(.waitingPlan, in: folders.kept))
      #expect(beside.write(Made.waiting) == .saved)
      gate.shut()
      #expect(folders.erase())
      gate.waiting.tryAgain()
      #expect(plan.write(PlanContents(Made.state)), "let go, there's nothing to try again")
      let names = try FileManager.default.contentsOfDirectory(atPath: folders.kept.path)
      #expect(names.isEmpty)
    }
  }
}

extension Saved {
  static var waitingPlan: Saved { plan.waiting! }
}
