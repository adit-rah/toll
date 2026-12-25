import Foundation
import Testing

/// A file as a version of the app wrote it, kept for good: `1.json`, and next to it `1.txt` with its
/// fields and every choice that could be in them.
struct Sample {
  let name: String
  let number: Int

  static let folder = URL(filePath: #filePath).deletingLastPathComponent()
    .appending(path: "Samples")

  private static func folder(_ name: String) -> URL {
    // A Keychain item's name goes on after the point.
    folder.appending(path: name.hasSuffix(".") ? String(name.dropLast()) : name)
  }
  private var folder: URL { Self.folder(name) }

  static func all(_ name: String) -> [Sample] {
    let files = (try? FileManager.default.contentsOfDirectory(atPath: folder(name).path)) ?? []
    return files.filter { $0.hasSuffix(".txt") }.compactMap { Int($0.dropLast(4)) }.sorted()
      .map { Sample(name: name, number: $0) }
  }

  func shape() throws -> Set<String> {
    let text = try String(contentsOf: folder.appending(path: "\(number).txt"), encoding: .utf8)
    return Set(text.split(separator: "\n").map(String.init))
  }

  /// Nil for what's in the Keychain: a key isn't something to keep a sample of.
  func file() throws -> Tree? {
    let url = folder.appending(path: "\(number).json")
    guard FileManager.default.fileExists(atPath: url.path) else { return nil }
    return try Tree(try Data(contentsOf: url))
  }

  func write(_ shape: Set<String>, _ file: Tree?) throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try Data((shape.sorted().joined(separator: "\n") + "\n").utf8)
      .write(to: folder.appending(path: "\(number).txt"))
    guard let file else { return }
    try (file.data(pretty: true) + Data("\n".utf8))
      .write(to: folder.appending(path: "\(number).json"))
  }
}

extension Code {
  /// Every choice there is, by its full name, with its cases as they're written in a file.
  static func choices(in code: [Code]) -> [String: [String]] {
    code.reduce(into: [:]) { all, file in
      let parts = file.path.split(separator: "/")
      guard parts.count > 3 else { return }
      for (name, cases) in file.choices { all["\(parts[2]).\(name)", default: []] += cases }
    }
  }

  private var choices: [(String, [String])] {
    let lines = text.components(separatedBy: "\n")
    return lines.indices.compactMap { index in
      guard let name = lines[index].firstMatch(of: /^\s*(?:\w+ )*enum (\w+)[^{]*\{/)?.output.1
      else { return nil }
      let depth = Self.indent(lines[index])
      let end = lines[(index + 1)...].firstIndex { Self.indent($0) <= depth } ?? index
      // What it's in, from the nearest line further out to the outermost.
      var names = [String(name)]
      var out = depth
      for above in lines[..<index].reversed() where Self.indent(above) < out {
        out = Self.indent(above)
        let type = above.firstMatch(of: /\b(?:struct|class|enum|extension|actor) ([\w.]+)/)
        if let type { names.insert(String(type.output.1), at: 0) }
      }
      let body =
        !lines[index].hasSuffix("}") ? lines[(index + 1)..<end].map { $0 } : [oneLine(lines[index])]
      return (names.joined(separator: "."), Self.cases(body))
    }
  }

  private func oneLine(_ line: String) -> String {
    String(line.drop { $0 != "{" }.dropFirst().prefix { $0 != "}" })
  }

  private static func cases(_ body: [String]) -> [String] {
    guard let depth = body.map(indent).min() else { return [] }
    var found: [String] = []
    var isCase = false
    for line in body {
      let bare = line.replacing(#/\s*//.*$/#, with: "").trimmingCharacters(in: .whitespaces)
      if indent(line) == depth, !bare.hasPrefix(")") {
        isCase = bare.hasPrefix("case ") || bare.hasPrefix("indirect case ")
        if isCase { found.append(bare.replacing(#/^(indirect )?case /#, with: "")) }
      } else if isCase {
        found[found.count - 1] += (bare.hasPrefix(")") ? "" : " ") + bare
      }
    }
    return found.flatMap(apart).map { one in
      // The text that's written, where it isn't the name.
      one.firstMatch(of: /^\w+ = "(.*)"$/).map { String($0.output.1) } ?? one
    }
  }

  /// `a, b(c: Int, d: Int)` is two.
  private static func apart(_ cases: String) -> [String] {
    var (parts, depth) = ([""], 0)
    for letter in cases {
      if letter == "(" || letter == "[" { depth += 1 }
      if letter == ")" || letter == "]" { depth -= 1 }
      if letter == ",", depth == 0 {
        parts.append("")
      } else {
        parts[parts.count - 1].append(letter)
      }
    }
    return parts.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
  }
}
