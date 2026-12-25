import Foundation
import Promises
import Testing

@testable import SavedFiles

struct MendTests {
  struct Key: CodingKey {
    var stringValue: String
    var intValue: Int?
    init(stringValue: String) { self.stringValue = stringValue }
    init(intValue: Int) { (stringValue, self.intValue) = ("\(intValue)", intValue) }
  }
  private static func cut(_ json: String, _ path: Any...) -> String? {
    var text = JSONText(Data(json.utf8))
    let keys = path.map { ($0 as? Int).map(Key.init(intValue:)) ?? Key(stringValue: "\($0)") }
    return text.cut(keys) == nil ? nil : String(decoding: text.bytes, as: UTF8.self)
  }

  @Test func onlyTheEntryGoes() {
    let json = #"{ "a" : [1, {"b": "}],\"", "c": null}, 3] , "d/e":{"f":[]}, "g":-1.5e3 }"#
    func without(_ part: String, _ rest: String = "") -> String {
      json.replacingOccurrences(of: part, with: rest)
    }
    #expect(Self.cut(json, "a", 0) == without("1, {", "{"))
    #expect(Self.cut(json, "a", 2) == without(", 3]", "]"))
    #expect(Self.cut(json, "a", 1, "b") == without(#""b": "}],\"", "#))
    #expect(Self.cut(json, "a", 1, "c") == without(#", "c": null"#))
    #expect(Self.cut(json, "g") == without(#", "g":-1.5e3"#))
    #expect(Self.cut(#"{"a":[1]}"#, "a", 0) == #"{"a":[]}"#)
    #expect(Self.cut(#"{"a":1}"#, "a") == "{}")
  }

  /// JSON writes a slash with a stroke before it, and a name can hold anything.
  @Test func aNameIsFoundHoweverItsWritten() {
    #expect(Self.cut(#"{"Europe\/Paris":1,"b":2}"#, "Europe/Paris") == #"{"b":2}"#)
    #expect(Self.cut(#"{"é\"\u0041":1,"b":2}"#, "é\"A") == #"{"b":2}"#)
    #expect(Self.cut(#"{"a":1,"3":{"x":1}}"#, "3") == #"{"a":1}"#)
  }

  @Test func whatIsntThereCostsWhatItsMissingFrom() {
    #expect(Self.cut(#"{"a":[{"b":1},{"c":1}]}"#, "a", 1, "b") == #"{"a":[{"b":1}]}"#)
    #expect(Self.cut(#"{"a":[1],"b":2}"#, "a", 5) == #"{"b":2}"#)
    #expect(Self.cut(#"{"a":1}"#, "b") == nil)
    #expect(Self.cut(#"{"a":1}"#) == nil)
  }

  @Test func aFieldIsPutWhereItBelongs() {
    func put(_ json: String, _ path: [String]) -> String? {
      var text = JSONText(Data(json.utf8))
      let done = text.put(
        [0x37], named: Key(stringValue: "n"), in: path.map(Key.init(stringValue:)))
      return done ? String(decoding: text.bytes, as: UTF8.self) : nil
    }
    #expect(put(#"{"a":1}"#, []) == #"{"n":7,"a":1}"#)
    #expect(put("{ }", []) == #"{"n":7 }"#)
    #expect(put(#"{"a":{"b":1}}"#, ["a"]) == #"{"a":{"n":7,"b":1}}"#)
    #expect(put(#"{"a":[1]}"#, ["a"]) == nil)
    #expect(put(#"{"n":1}"#, []) == nil)
  }

  /// Every beginning of a file, and every byte of it turned into every other kind.
  @Test func brokenJSONNeverStopsTheApp() {
    let json = Array(#"{"a":[1,{"b":"x\\"},null],"c":{"d":2}}"#.utf8)
    let paths: [[Key]] = [
      [Key(stringValue: "a"), Key(intValue: 1), Key(stringValue: "b")],
      [Key(stringValue: "c"), Key(stringValue: "d")], [Key(stringValue: "z")],
    ]
    func tryAll(_ bytes: [UInt8]) {
      for path in paths {
        var text = JSONText(Data(bytes))
        _ = text.value(at: path)
        _ = text.put([0x37], named: Key(stringValue: "n"), in: path)
        _ = text.cut(path)
      }
    }
    for end in 0...json.count { tryAll(Array(json[..<end])) }
    for at in json.indices {
      for byte in Array(#"{}[],:"\ 1"#.utf8) + [0, 255] {
        var bad = json
        bad[at] = byte
        tryAll(bad)
      }
    }
  }

  private enum Kind: String, Codable { case one, two }
  private struct Entry: Codable, Equatable {
    var id: Int
    var kind: Kind
    var note: Kind?
  }
  private struct Whole: Codable {
    var entries: [Entry] = []
    var byName: [String: Entry] = [:]
    var pairs: [UUID: Kind] = [:]
    var kind: Kind?
    var level = Kind.two
  }
  private static func whole(_ json: String, new: Whole? = nil) -> (value: Whole, lost: Set<String>)?
  {
    let fresh = new.flatMap { try? JSONEncoder().encode($0) }.map(JSONText.init)
    return Mend(new: fresh).read(Whole.self, from: Data(json.utf8))
  }

  @Test func aBadEntryCostsOneEntry() throws {
    let read = try #require(
      Self.whole(
        #"""
        {"entries":[{"id":1,"kind":"one"},{"id":2,"kind":"three"},{"id":"x","kind":"one"},null,
         {"id":5,"kind":"two","note":"three"}],"byName":{"a":{"id":1},"b":{"id":2,"kind":"two"}},
         "pairs":[],"kind":"three","level":"one"}
        """#))
    // A field it can do without is all that goes.
    #expect(read.value.entries == [Entry(id: 1, kind: .one), Entry(id: 5, kind: .two)])
    #expect(read.value.byName == ["b": Entry(id: 2, kind: .two)])
    #expect(read.value.kind == nil && read.value.level == .one)
    #expect(read.lost == ["entries", "byName.a", "kind"])
  }

  /// Names that aren't text are written as a list of pairs. With one of a pair gone, nothing in it may
  /// be put with its neighbor.
  @Test func pairsAreNeverMixedUp() throws {
    let read = try #require(
      Self.whole(
        #"{"entries":[],"byName":{},"pairs":["\#(UUID())","three","\#(UUID())","two"],"level":"one"}"#,
        new: Whole()))
    #expect(read.value.pairs.isEmpty && read.lost == ["pairs"])
  }

  /// With a new value to take it from, a field that has to be there starts over by itself.
  @Test func aFieldThatHasToBeThereStartsOver() throws {
    let json = #"{"entries":[{"id":1,"kind":"one"}],"level":"three","pairs":[]}"#
    #expect(Self.whole(json) == nil)
    let read = try #require(Self.whole(json, new: Whole()))
    #expect(read.value.entries == [Entry(id: 1, kind: .one)] && read.value.level == .two)
    // One that was never there is a field from after this file, and nothing was lost.
    #expect(read.lost == ["level"])
  }

  @Test func whatIsntThisFileAtAllIsntRead() {
    for json in ["", "{", "[]", "3", "{}", #"{"entries":3}"#, #"{"entries":[}"#] {
      #expect(Self.whole(json) == nil, "\(json)")
    }
  }

  @Test func soMuchBrokenIsAnotherShape() {
    let bad = (0..<300).map { #"{"id":\#($0)}"# }.joined(separator: ",")
    #expect(Self.whole(#"{"entries":[\#(bad)]}"#, new: Whole()) == nil)
  }
}
