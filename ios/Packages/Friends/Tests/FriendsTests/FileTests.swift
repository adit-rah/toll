import Foundation
import Friends
import FriendsDevice
import Promises
import SavedFiles
import Testing

struct FileTests {
  @Test func theListIsKeptInItsFile() throws {
    let folder = FileManager.default.temporaryDirectory
      .appendingPathComponent("friends-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = try #require(FriendsFile(kept: folder))
    #expect(file.read() == .nothing)
    #expect(file.write(Circle()))
    #expect(file.read() == .circle(Circle()))
    let url = folder.appendingPathComponent("friends.json")
    try Data("not a list".utf8).write(to: url)
    #expect(file.read() == .broken)
    // Whoever begins again keeps it beside the new one.
    #expect(file.write(Circle()))
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == 2)
    #expect(!Saved.friendsList.isInBackup)
  }

  @Test func passesAreLongAndNeverTheSame() {
    let passes = Set((0..<200).map { _ in WritePass.new() })
    #expect(passes.count == 200 && passes.allSatisfy { $0.secret.count == 43 })
  }
}
