import Foundation
import Testing

@testable import SavedFiles

/// What's on people's phones was written by some version of the app, and every later one has to read it.
/// So each file has a sample of every shape it's had. docs/saved-data.md says how a shape is changed.
struct SamplesTests {
  /// Set by ios/scripts/new-sample.sh: the samples a released version has, which stay as they are.
  private static let released = ProcessInfo.processInfo.environment["RELEASED_SAMPLES"]
    .map { Set($0.split(separator: "\n").map(String.init)) }

  /// The train writes the samples, so a branch is only told. What gets a gate has to have them.
  private static let areDue = ProcessInfo.processInfo.environment["SAMPLES_ARE_DUE"] == "1"

  private static func isInKeychain(_ name: String) -> Bool {
    Saved.all.contains { $0.file.id == name && !$0.place.isFile }
  }

  private static func shape(
    _ filled: [Filled], isFile: Bool, choices: [String: [String]]
  ) throws -> Set<String> {
    try filled.reduce(into: []) { all, one in
      all.formUnion(try one.written().shape())
      for type in one.faults().met {
        for choice in choices[type] ?? [] { all.insert("\(type) can be \(choice)") }
      }
    }
  }

  @Test func theNewestSampleIsTodaysShape() throws {
    let choices = Code.choices(in: try Code.ofTheApp())
    #expect(choices.count > 50)
    for (name, filled) in try NothingForgottenTests.filled() {
      let isFile = !Self.isInKeychain(name)
      let today = try Self.shape(filled, isFile: isFile, choices: choices)
      let newest = Sample.all(name).last
      let was = try newest?.shape() ?? []
      if was == today { continue }
      if let released = Self.released {
        let number = newest?.number ?? 1
        // A Keychain item's name goes on after the point, and its folder's doesn't.
        let folder = name.hasSuffix(".") ? String(name.dropLast()) : name
        let isReleased = released.contains { $0.hasSuffix("/Samples/\(folder)/\(number).txt") }
        try Sample(name: name, number: isReleased ? number + 1 : number)
          .write(today, isFile ? filled.first?.written() : nil)
        continue
      }
      let lines =
        was.subtracting(today).sorted().map { "- \($0)" }
        + today.subtracting(was).sorted().map { "+ \($0)" }
      guard Self.areDue else {
        print("::warning::\(name) needs a new sample, which the train writes: \(lines)")
        continue
      }
      Issue.record(
        """
        \(name) isn't written the way its newest sample is:
        \(lines.joined(separator: "\n"))
        Files on people's phones still have the old shape. docs/saved-data.md says what to do, and \
        the train adds the sample (ios/scripts/new-sample.sh).
        """)
    }
  }

  @Test func everySampleStillOpensWithNothingLeftOut() throws {
    for (name, filled) in try NothingForgottenTests.filled() where !Self.isInKeychain(name) {
      let one = try #require(filled.first)
      for sample in Sample.all(name) {
        let file = try #require(try sample.file())
        let read = try one.read(file)
        #expect(read?.lost == [], "\(name) \(sample.number)")
      }
    }
  }

  /// A field that's gone or holds something else now can't be read from an older file without a step.
  @Test func whatIsTakenAwayHasAStep() throws {
    for name in try NothingForgottenTests.filled().keys where !Self.isInKeychain(name) {
      let samples = Sample.all(name)
      for (old, new) in zip(samples, samples.dropFirst()) {
        let gone = try old.shapeInside().subtracting(new.shapeInside())
        guard !gone.isEmpty, case .number(let was) = try old.file()?["schema"],
          case .number(let now) = try new.file()?["schema"]
        else { continue }
        #expect(
          now > was, "\(name) \(new.number) needs the next schema and a step, for \(gone.sorted())")
      }
    }
  }

  /// Only what the released file itself hasn't got may be called made up.
  @Test func whatWasNeverHeldIsNotInTheReleasedFile() throws {
    for (place, starts) in Sample.neverHeld {
      let parts = place.split(separator: "/")
      let sample = Sample(name: String(parts[0]), number: try #require(Int(parts[1])))
      let value = try #require(try sample.released()?["value"])
      let madeUp = try sample.shape().filter { line in starts.contains(where: line.hasPrefix) }
      #expect(madeUp.count >= starts.count)
      for line in madeUp where line.hasPrefix("value.") {
        let field = String(line.dropFirst("value.".count).prefix { $0 != "[" && $0 != ":" })
        #expect(value[field] == nil, "\(place) does have \(field)")
      }
    }
  }

  /// Its own type leaves out what it can't read before the store can hear of it, so no copy is put
  /// aside either.
  private static let leavesOutByItself: Set = ["messages.json"]

  /// Where a lost entry may have held an "off", `messages.json` also goes quiet. MessagesTests holds
  /// that it only ever gets quieter.
  private static func isQuieting(_ path: String) -> Bool {
    [".off", ".unsettled", ".answeredQuestions", ".friendSound"].contains { path.hasPrefix($0) }
      || path.hasPrefix(".kinds.") && path.hasSuffix(".fewer")
  }

  /// Each value in turn holds something nobody expects.
  @Test func oneBrokenValueCostsItsEntry() throws {
    for (name, filled) in try NothingForgottenTests.filled() {
      guard let one = filled.first(where: \.isMended) else { continue }
      var isHeard = false
      for sample in Sample.all(name) {
        let file = try #require(try sample.file())
        let whole = try #require(try one.read(file)).fields
        // Older ones have nothing around what they hold.
        let depth = file["value"] == nil ? 0 : 1
        for (at, tree) in file.broken() where at.count > depth && at != ["schema"] {
          let place = "\(name) \(sample.number), \(at.joined(separator: "."))"
          let read = try #require(try one.read(tree), "\(place) cost the whole file")
          if Self.leavesOutByItself.contains(name) {
            isHeard = isHeard || !read.lost.isEmpty
          } else {
            #expect(!read.lost.isEmpty, "\(place) is gone, and nobody hears of it")
          }
          // Anything else is as it was.
          let entry = ".\(at[depth])"
          func rest(_ fields: [String: String]) -> [String: String] {
            fields.filter {
              $0.key != entry && !$0.key.hasPrefix(entry + ".")
                && !(name == "messages.json" && Self.isQuieting($0.key))
            }
          }
          #expect(rest(read.fields) == rest(whole), "\(place) cost something else")
        }
      }
      #expect(!isHeard, "\(name) says what it lost now, so it needn't be excused")
    }
  }

  /// Files that say no version, each with its reason. A new one says it.
  private static let saysNoVersion = [
    "lock-spare.json": "One time, which the lock reads when its book is gone"
  ]

  /// A sample that no version of the app wrote says nothing about what's on anyone's phone.
  @Test func everySampleHasAVersionTheCodeWrites() throws {
    for (name, filled) in try NothingForgottenTests.filled() where !Self.isInKeychain(name) {
      let today = try #require(filled.first).written()
      #expect(
        (today["schema"] == nil) == (Self.saysNoVersion[name] != nil),
        "\(name) is filled in with something else than the code that saves it")
      for sample in Sample.all(name) {
        let file = try #require(try sample.file())
        #expect(
          (file["schema"] == nil) == (today["schema"] == nil),
          "\(name) \(sample.number) isn't the way the app writes it")
        for (was, now) in [
          (file["schema"], today["schema"]),
          (file["value"]?["schema"], today["value"]?["schema"] ?? today["schema"]),
        ] {
          guard case .number(let was) = was else { continue }
          guard case .number(let now) = now else {
            Issue.record("\(name) has no version now, and \(sample.number) has")
            continue
          }
          #expect(was <= now, "\(name) \(sample.number)")
        }
      }
    }
  }

  @Test func choicesAreFoundInTheCode() {
    let code = Code(
      path: "New/Sources/New/A.swift",
      text: """
        struct Outer {
          public enum Kind: String, Codable {
            /// Not a case, whatever is said here: case none
            case one, two = "second"
            case three(
              Int, at: Date)  // and why
            var name: String {
              switch self {
              case .one: "a"
              default: "b"
              }
            }
          }
          enum Short { case yes, no }
        }
        extension Outer.Kind {
          enum Deep { case only }
        }
        """)
    #expect(
      Code.choices(in: [code]) == [
        "New.Outer.Kind": ["one", "second", "three( Int, at: Date)"],
        "New.Outer.Short": ["yes", "no"],
        "New.Outer.Kind.Deep": ["only"],
      ])
  }
}
