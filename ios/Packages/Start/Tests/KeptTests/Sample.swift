import Foundation
import Testing

/// A file as a version of the app wrote it, kept for good: `1.json`, and next to it `1.txt` with its
/// fields and every choice that could be in them.
struct Sample {
  let name: String
  let number: Int

  /// Released samples that no app ever wrote, by name and number. A released one is never changed, so
  /// `<number>.written.json` beside it is read in its place: a file that version's own code saved.
  static let neverWritten = [
    // Its version was made up. 881e89ae has v0.4.0 write a real one, which says 1.
    "plan.json/1",
    // They have nothing around the book, which the lock can't read. 881e89ae has v0.4.0 write both.
    "lock.json/1", "lock-beside.json/1",
  ]

  /// What the list of a released sample says and its file never had. The home screen's order was filled
  /// in here before anything kept it: v0.4.1 has no code that writes it.
  static let neverHeld = [
    "settings.json/2": ["Promises.HomeOrder.Part can be ", "value.order[]: ", "value.hidden[]: "]
  ]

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

  /// The same whether or not the file says its version around what it holds.
  func shapeInside() throws -> Set<String> {
    var shape = try shape()
    let madeUp = Self.neverHeld["\(name)/\(number)"] ?? []
    shape = shape.filter { line in !madeUp.contains(where: line.hasPrefix) }
    guard shape.contains(where: { $0.hasPrefix("value.") }) else { return shape }
    return Set(
      shape.filter { $0 != "schema: whole number" }.map {
        $0.hasPrefix("value.") ? String($0.dropFirst("value.".count)) : $0
      })
  }

  /// Nil for what's in the Keychain: a key isn't something to keep a sample of.
  func file() throws -> Tree? {
    try read(Self.neverWritten.contains("\(name)/\(number)") ? "\(number).written" : "\(number)")
  }

  /// As it was released, whoever wrote it.
  func released() throws -> Tree? { try read("\(number)") }

  private func read(_ file: String) throws -> Tree? {
    let url = folder.appending(path: "\(file).json")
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
      guard lines[index].contains("enum "),
        let name = lines[index].firstMatch(of: /^\s*(?:\w+ )*enum (\w+)[^{]*\{/)?.output.1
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
