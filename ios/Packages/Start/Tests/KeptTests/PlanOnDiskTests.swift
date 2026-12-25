import Foundation
import Promises
import Testing

@testable import PlanEngine
@testable import SavedFiles
@testable import StartDevice

/// The plan and the file it's kept in, together.
struct PlanOnDiskTests {
  /// Everything filled in, in the version the app writes.
  private static let state: State = {
    var state = Made.state
    state.schema = State.current
    return state
  }()

  private func inFolder(_ use: (URL, GatedPlan) throws -> Void) throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    try use(folder, try #require(GatedPlan(kept: folder, gate: Gate())))
  }

  /// The file as it is, with something else for the answer about health.
  private func breakTheAnswer(in file: URL) throws {
    var all = try #require(
      try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
    var value = try #require(all["value"] as? [String: Any])
    var answers = try #require(value["answers"] as? [String: Any])
    answers["health"] = "somethingNew"
    value["answers"] = answers
    all["value"] = value
    try JSONSerialization.data(withJSONObject: all).write(to: file)
  }

  @Test func oneOddAnswerCostsThatAnswerAndThePlanHearsOfIt() throws {
    try inFolder { folder, plan in
      let file = folder.appending(path: "plan.json")
      #expect(plan.read() == .nothing)
      #expect(plan.write(PlanContents(Self.state)))
      #expect(plan.read() == .contents(PlanContents(Self.state), lost: []))

      try breakTheAnswer(in: file)
      let broken = try Data(contentsOf: file)
      guard case .contents(let contents, let lost) = plan.read() else {
        Issue.record("the whole plan is gone")
        return
      }
      #expect(lost.contains { $0.hasPrefix("answers") })
      #expect(contents.state.days == Self.state.days)

      // As it was, beside the new one, until someone wants something forgotten.
      let copy = folder.appending(path: "plan.aside-1.json")
      #expect(plan.write(contents))
      let kept = try Data(contentsOf: copy)
      #expect(kept == broken)
      plan.deleteCopies()
      #expect(!FileManager.default.fileExists(atPath: copy.path))
      #expect(FileManager.default.fileExists(atPath: file.path))
    }
  }

  /// The way the plan was written before it had a store.
  @Test func aFileWithNoWrapperStillReads() throws {
    try inFolder { folder, plan in
      let file = folder.appending(path: "plan.json")
      try #require(Self.state.encoded).write(to: file)
      #expect(plan.read() == .contents(PlanContents(Self.state), lost: []))
    }
  }

  @Test func afterItsLetGoNothingIsWritten() throws {
    try inFolder { folder, plan in
      plan.gate.shut()
      #expect(plan.write(PlanContents(Self.state)))
      #expect(plan.read() == .nothing)
      let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
      #expect(names.isEmpty)
    }
  }
}
