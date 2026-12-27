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

  /// The files come in the same order in every report, so a hidden one's place, its size or that it isn't
  /// there would tell which it is. It comes last, with whether it can be read, or not at all.
  static func lines(_ files: [FileLook], _ names: inout Names) -> [String] {
    let listed = files.filter { Quiet.files.contains($0.name) }
    let gone = listed.filter { $0.state == .isGone }.map(\.name)
    let hidden = files.filter { !Quiet.files.contains($0.name) }.compactMap { look -> String? in
      switch look.state {
      case .isGone: nil
      case .shut: "- \(names.file(look.name)): can't be opened now"
      case .there(_, _, let reads):
        "- \(names.file(look.name)): \(reads ? "readable" : "older, or not all of it readable")"
      }
    }
    return ["Files:"] + listed.compactMap(\.words) + hidden
      + (gone.isEmpty ? [] : ["Not there: \(gone.joined(separator: ", "))"])
  }
}
