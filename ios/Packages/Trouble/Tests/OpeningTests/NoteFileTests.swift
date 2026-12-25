import Foundation
import Testing

@testable import Opening
@testable import OpeningOnPhone

@Suite struct NoteFileTests {
  private let folder = FileManager.default.temporaryDirectory
    .appending(path: "opening-\(UUID().uuidString)")
  private var url: URL { folder.appending(path: "Application Support/opening") }

  @Test func aNoteOnARealDiskIsFoundByTheNextOpening() throws {
    defer { try? FileManager.default.removeItem(at: folder) }
    for _ in 0..<2 { OpeningWatch(NoteFile(url: url), build: "42").seen(at: Date()) }
    let third = OpeningWatch(NoteFile(url: url), build: "42")
    #expect(third.isBare)
    #expect(try Data(contentsOf: url).count == OpeningNote.size)
  }

  /// Something else lies where the note goes: a folder, or a file nobody may open.
  @Test func whatIsInTheWayIsNoReasonToStop() throws {
    defer { try? FileManager.default.removeItem(at: folder) }
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    let opening = OpeningWatch(NoteFile(url: url), build: "42")
    opening.seen(at: Date())
    #expect(!opening.isBare)
  }

  /// A longer file from who knows where: its start is ours again after one write.
  @Test func aLongFileIsReadByItsStart() throws {
    defer { try? FileManager.default.removeItem(at: folder) }
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(repeating: 0x41, count: 5000).write(to: url)
    for _ in 0..<2 { OpeningWatch(NoteFile(url: url), build: "42").seen(at: Date()) }
    #expect(OpeningWatch(NoteFile(url: url), build: "42").isBare)
  }
}
