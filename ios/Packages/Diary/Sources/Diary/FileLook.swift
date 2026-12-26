import Foundation
import SavedFiles

/// One file from the list as it is now: whether it's there and can be read, and never what's in it.
public struct FileLook: Sendable, Equatable {
  enum State: Sendable, Equatable {
    case isGone
    /// Such as before the phone is first unlocked.
    case shut
    case there(bytes: Int, version: Int?, reads: Bool)
  }
  let name: String
  let state: State

  /// `isOdd`: the app found something in it that it couldn't read, or an older version.
  init(_ name: String, _ found: OnDisk, _ isOdd: Bool) {
    self.name = name
    switch found {
    case .nothing: state = .isGone
    case .shut: state = .shut
    case .data(let data):
      let head = try? JSONDecoder().decode(Head.self, from: data)
      let isJSON = name.split(separator: ".").last == "json"
      state = .there(
        bytes: data.count, version: head?.schema, reads: !isOdd && (head != nil || !isJSON))
    }
  }
  private struct Head: Decodable { var schema: Int? }

  /// Nil for one that isn't there.
  private var words: String? {
    switch state {
    case .isGone: nil
    case .shut: "- \(name): can't be opened now"
    case .there(let bytes, let version, let reads):
      "- \(name): \(bytes) bytes, \(version.map { "version \($0)" } ?? "no version"), "
        + (reads ? "readable" : "older, or not all of it readable")
    }
  }

  static func lines(_ files: [FileLook]) -> [String] {
    let gone = files.filter { $0.state == .isGone }.map(\.name)
    return ["Files:"] + files.compactMap(\.words)
      + (gone.isEmpty ? [] : ["Not there: \(gone.joined(separator: ", "))"])
  }
}
