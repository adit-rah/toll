import Foundation
import FriendsDevice
import Promises
import Testing

@testable import Friends

/// The friends list as 0.4.0 left it on a phone, read by this version.
struct FriendsOnDiskTests {
  @Test func theFirstReleasedListReadsWholeAndIsKeptAside() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appending(path: "friends.json")
    let (old, lists) = try Self.released()
    try old.write(to: url)

    let file = try #require(FriendsFile(kept: folder))
    guard case .circle(var circle) = file.read() else {
      Issue.record("the whole list is gone")
      return
    }
    #expect(circle.unread == nil)
    #expect(!circle.checksAll)
    #expect(
      circle.letters.last?.content
        == .gift(WindowID(rawValue: "lake"), receipt: Data([1, 2, 3]), again: nil))
    let now = try Self.lists(in: JSONEncoder().encode(circle))
    for (name, count) in lists { #expect(now[name] == count, "\(name)") }

    // Nothing changes on the phone until there's something to write, and then the old one stays.
    #expect(try Data(contentsOf: url) == old)
    circle.mustClose.toggle()
    #expect(file.write(circle))
    #expect(try Data(contentsOf: folder.appending(path: "friends.aside-1.json")) == old)
    #expect(file.read() == .circle(circle))
  }

  /// The released sample, with a gift on its way too, and how many are in each of its lists.
  private static func released() throws -> (Data, [String: Int]) {
    let sample = try Data(contentsOf: Sample.folder.appending(path: "friends.json/1.json"))
    var all = try #require(try JSONSerialization.jsonObject(with: sample) as? [String: Any])
    #expect(all["schema"] as? Int == 1)
    var value = try #require(all["value"] as? [String: Any])
    var letters = try #require(value["letters"] as? [[String: Any]])
    var gift = try #require(letters.first)
    gift["content"] = ["gift": ["_0": "lake", "receipt": "AQID"]]
    letters.append(gift)
    value["letters"] = letters
    all["value"] = value
    let lists = value.compactMapValues { ($0 as? [Any])?.count }
    return (try JSONSerialization.data(withJSONObject: all), lists)
  }

  private static func lists(in data: Data) throws -> [String: Int] {
    let value = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    return value.compactMapValues { ($0 as? [Any])?.count }
  }
}
