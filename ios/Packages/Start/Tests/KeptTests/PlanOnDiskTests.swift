import Foundation
import Promises
import Testing

@testable import PlanEngine
@testable import SavedFiles
@testable import StartDevice

/// The plan and the file it's kept in, together.
struct PlanOnDiskTests {
  private static let state = Made.state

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

  /// The file a phone with 0.4.0 has, which that version's own code saved.
  @Test func thePlanFrom040KeepsEverything() throws {
    try inFolder { folder, plan in
      let old = try #require(try Sample(name: "plan.json", number: 1).file())
      let file = folder.appending(path: "plan.json")
      try old.data().write(to: file)
      guard case .contents(let contents, let lost) = plan.read() else {
        Issue.record("the plan from 0.4.0 can't be read")
        return
      }
      #expect(lost == [])
      let again = try Tree(try #require(contents.state.encoded))
      #expect(again.sorted() == old.sorted())

      // The first change writes it in today's shape, and the old one stays beside it.
      #expect(plan.write(contents))
      #expect(plan.read() == .contents(contents, lost: []))
    }
  }

  /// The first sample says version 9, which nobody has written yet.
  @Test func aPlanFromANewerVersionIsLeftAlone() throws {
    try inFolder { folder, plan in
      let newer = try #require(try Sample(name: "plan.json", number: 1).released()).data()
      let file = folder.appending(path: "plan.json")
      try newer.write(to: file)
      #expect(plan.read() == .unreadable)
      #expect(!plan.write(PlanContents(Self.state)))
      let kept = try Data(contentsOf: file)
      #expect(kept == newer)
      let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
      #expect(names == ["plan.json"])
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
