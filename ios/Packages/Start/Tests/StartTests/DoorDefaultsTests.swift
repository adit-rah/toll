import Foundation
import Testing

/// A wrapper behind the door that leaves out a method with a default compiles, and the default runs
/// in place of the real part. Swift can't be asked about that, so the sources are read.
struct DoorDefaultsTests {
  @Test func everyWrapperPassesOnWhatHasADefault() throws {
    let found = Sources(try Self.everySource())
    // The check is worthless if it finds nothing to look at.
    #expect(found.wrappers.count >= 8)
    #expect(found.defaults["MessagePart"]?.contains("heard(_:at:)") == true)
    #expect(found.fallThroughs() == [])
  }

  @Test func aWrapperThatLeavesOneOutFails() {
    let planted = """
      protocol Base: Sendable { func ping() }
      protocol Part: Base {
        func heard(_ command: Int, at now: Date) async
        var count: Int { get }
      }
      extension Base { func ping() {} }
      extension Part {
        func heard(_ command: Int, at now: Date) async {
          if command == 0 { count.signum() }
        }
        var count: Int { 0 }
        func helper() {}
      }
      final class Doored: Part { let door: Door }
      """
    #expect(
      Sources([planted]).fallThroughs() == [
        "Doored leaves count to the default", "Doored leaves heard(_:at:) to the default",
        "Doored leaves ping() to the default",
      ])
    let passedOn = planted.replacingOccurrences(
      of: "let door: Door }",
      with: "let door: Door\n  var count: Int { 1 }\n  func ping() {}\n}\n"
        + "extension Doored { func heard(_ c: Int, at time: Date) async {} }")
    #expect(Sources([passedOn]).fallThroughs() == [])
  }

  private static func everySource() throws -> [String] {
    let packages = URL(filePath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let files = FileManager.default
    return try files.contentsOfDirectory(atPath: packages.path).flatMap { package in
      let sources = packages.appending(path: "\(package)/Sources")
      return try (files.enumerator(atPath: sources.path)?.compactMap { $0 as? String } ?? [])
        .filter { $0.hasSuffix(".swift") }
        .map { try String(contentsOf: sources.appending(path: $0), encoding: .utf8) }
    }
  }
}

/// Protocols, their defaults and the wrappers, as the sources declare them.
private struct Sources {
  /// What each protocol asks for, and what it inherits.
  private var required: [String: Set<String>] = [:]
  private var inherits: [String: [String]] = [:]
  private var declared: [String: Set<String>] = [:]
  private var conforms: [String: [String]] = [:]
  private(set) var defaults: [String: Set<String>] = [:]
  /// Types that hold a door or a gate: what stands between a page and a real part.
  private(set) var wrappers: Set<String> = []

  init(_ files: [String]) {
    let header =
      /(?m)^[ \t]*(?:(?:public|package|private|fileprivate|final|indirect)[ \t]+)*(protocol|class|struct|actor|extension)[ \t]+([A-Za-z_][A-Za-z0-9_.]*)(?:<[^>{]*>)?([^{]*)\{/
    for file in files {
      let code = file.replacing(/\/\/[^\n]*/, with: "")
        .replacing(/"(?:\\.|[^"\\\n])*"/, with: "\"\"")
      for match in code.matches(of: header) {
        let kind = String(match.1)
        let name = String(match.2)
        let after = String(match.3)
        let body = Self.body(code[match.range.upperBound...])
        let parents = Self.parents(after)
        switch kind {
        case "protocol":
          inherits[name, default: []] += parents
          required[name, default: []].formUnion(Self.members(body))
        case "extension":
          conforms[name, default: []] += parents
          declared[name, default: []].formUnion(Self.members(body))
        default:
          conforms[name, default: []] += parents
          declared[name, default: []].formUnion(Self.members(body))
          if body.contains(/\b(?:let|var)\s+(?:door\s*:\s*Door|gate\s*:\s*Gate)\b(?!\?)/) {
            wrappers.insert(name)
          }
        }
      }
    }
    for name in required.keys { defaults[name] = declared[name] ?? [] }
  }

  func fallThroughs() -> [String] {
    wrappers.flatMap { wrapper -> [String] in
      let all = family(conforms[wrapper] ?? [])
      let asked = Set(all.flatMap { required[$0] ?? [] })
      let given = Set(all.flatMap { defaults[$0] ?? [] })
      return asked.intersection(given).subtracting(declared[wrapper] ?? []).map {
        "\(wrapper) leaves \($0) to the default"
      }
    }.sorted()
  }

  private func family(_ protocols: [String]) -> Set<String> {
    var seen: Set<String> = []
    var next = protocols
    while let name = next.popLast() {
      if seen.insert(name).inserted { next += inherits[name] ?? [] }
    }
    return seen
  }

  private static func parents(_ clause: String) -> [String] {
    let list = clause.split(separator: "where").first.map(String.init) ?? ""
    guard let colon = list.firstIndex(of: ":") else { return [] }
    return list[list.index(after: colon)...].split(separator: ",").compactMap {
      $0.split(whereSeparator: { $0.isWhitespace || $0 == "." }).last.map(String.init)
    }
  }

  /// What's between the brace just passed and its partner.
  private static func body(_ rest: Substring) -> Substring {
    var depth = 1
    for index in rest.indices {
      if rest[index] == "{" { depth += 1 }
      if rest[index] == "}" { depth -= 1 }
      if depth == 0 { return rest[..<index] }
    }
    return rest
  }

  /// The methods and properties directly in a body: `name(label:_:)` or `name`.
  private static func members(_ body: Substring) -> Set<String> {
    var top = ""
    var depth = 0
    for character in body {
      if character == "}" { depth -= 1 }
      if depth == 0 { top.append(character) }
      if character == "{" { depth += 1 }
    }
    var found = Set(top.matches(of: /\bvar\s+(\w+)\s*:/).map { String($0.1) })
    for match in top.matches(of: /\bfunc\s+(\w+)\s*(?:<[^>(]*>)?\(/) {
      var labels = ""
      var depth = 0
      var parameter = ""
      func close() {
        if let first = parameter.split(whereSeparator: \.isWhitespace).first {
          labels += first.prefix { $0 != ":" } + ":"
        }
        parameter = ""
      }
      for character in top[match.range.upperBound...] {
        if depth == 0 && character == ")" { break }
        if "([<".contains(character) { depth += 1 }
        if ")]>".contains(character), parameter.last != "-" { depth -= 1 }
        if depth == 0 && character == "," { close() } else { parameter.append(character) }
      }
      close()
      found.insert("\(match.1)(\(labels))")
    }
    return found
  }
}
