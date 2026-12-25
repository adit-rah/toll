import EarlierFiles
import Foundation
import Promises
import Testing

@testable import SavedFiles
@testable import Start

/// The first opening after the update, on what the earlier app really wrote. Every one of them starts
/// every part and has their times, so what's shown is home, or setup's one question.
@Suite struct EarlierShapesTests {
  private static let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
  }()
  private static let samples = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent()
    .appending(path: "SavedFiles/Tests/EarlierFilesTests/Samples")
  private static let names =
    ((try? FileManager.default.contentsOfDirectory(atPath: samples.path)) ?? [])
    .filter { $0.hasSuffix(".json") }.sorted()

  /// The night's lock is on, as in every sample.
  private static let now = Date(timeIntervalSince1970: 1_794_956_400)

  /// The one folder of a phone, gone when `use` is over.
  private func opened(
    _ state: Data, nights: String = "", at now: Date = now,
    _ use: (Started, Phone) async throws -> Void
  ) async throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    try state.write(to: folder.appending(path: EarlierNames.state))
    try Data(nights.utf8).write(to: folder.appending(path: EarlierNames.nights))
    var before = Phone()
    before.earlierFiles = folder
    let phone = PretendStart(before)
    let started = await Starter(phone).start(at: now, in: Self.calendar)
    try await use(started, phone.phone)
    #expect(try Data(contentsOf: folder.appending(path: EarlierNames.state)) == state)
  }

  private func opensWhole(_ started: Started, at now: Date = now) {
    #expect(started.off.isEmpty)
    #expect(started.reading.isEmpty)
    #expect(started.lock?.usual() != nil)
    // The plan is new to them: its one question is what comes first.
    #expect(started.planState(at: now) == .notMade)
    #expect(started.maySetUp)
  }

  @Test func theSamplesAreFound() { #expect(Self.names.count == 26) }

  @Test(arguments: names) func everyReleasedShapeOpens(_ name: String) async throws {
    let state = try Data(contentsOf: Self.samples.appending(path: name))
    try await opened(state) { started, _ in opensWhole(started) }
  }

  enum Person: CaseIterable, Sendable {
    /// Their free nights are over and they didn't buy.
    case ended
    case yearsOfNights
    case lockedNow
    /// The first opening is after the night's lock has ended.
    case morning
  }

  @Test(arguments: Person.allCases) func everyKindOfPersonOpens(_ person: Person) async throws {
    let file = try Data(contentsOf: Self.samples.appending(path: "v15.json"))
    var state = try #require(try JSONSerialization.jsonObject(with: file) as? [String: Any])
    let write = ISO8601DateFormatter()
    let began = Self.now.addingTimeInterval(-9 * 86_400)
    state["trial"] = [
      "start": write.string(from: began), "entitled": person != .ended,
      "purchased": person != .ended,
    ]
    if person != .lockedNow { state["runtime"] = [String: Any]() }
    let count = person == .yearsOfNights ? 800 : 9
    let nights = (1...count).reversed().map { back in
      let lock = Self.now.addingTimeInterval(Double(-back) * 86_400 - 1_800)
      let (from, to) = (
        write.string(from: lock), write.string(from: lock.addingTimeInterval(30_600))
      )
      return """
        {"night":"\(from.prefix(10))","planned_bedtime":"\(from)","planned_wake":"\(to)",\
        "block_start":"\(from)","block_end":"\(to)"}
        """
    }
    let now = person == .morning ? Self.now.addingTimeInterval(36_000) : Self.now
    let data = try JSONSerialization.data(withJSONObject: state)
    try await opened(data, nights: nights.joined(separator: "\n"), at: now) { started, phone in
      opensWhole(started, at: now)
      #expect(phone.broughtNights?.count == count)
    }
  }

  /// One that can't be read is said, and the rest of the app still opens.
  @Test func aCutOffFileStillOpens() async throws {
    let file = try Data(contentsOf: Self.samples.appending(path: "v15.json"))
    try await opened(file.prefix(file.count / 2)) { started, _ in
      #expect(started.off == [.handOver])
      #expect(started.lock != nil && started.maySetUp)
    }
  }
}
