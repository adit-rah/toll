import Foundation

/// A file as it's written, whatever type it was.
enum Tree: Codable, Equatable {
  case nothing
  case yesOrNo(Bool)
  case number(Double)
  case text(String)
  case list([Tree])
  case fields([String: Tree])

  init(_ data: Data) throws { self = try JSONDecoder().decode(Tree.self, from: data) }

  init(from decoder: any Decoder) throws {
    let box = try decoder.singleValueContainer()
    if box.decodeNil() {
      self = .nothing
    } else if let yes = try? box.decode(Bool.self) {
      self = .yesOrNo(yes)
    } else if let number = try? box.decode(Double.self) {
      self = .number(number)
    } else if let text = try? box.decode(String.self) {
      self = .text(text)
    } else if let list = try? box.decode([Tree].self) {
      self = .list(list)
    } else {
      self = .fields(try box.decode([String: Tree].self))
    }
  }

  func encode(to encoder: any Encoder) throws {
    var box = encoder.singleValueContainer()
    switch self {
    case .nothing: try box.encodeNil()
    case .yesOrNo(let yes): try box.encode(yes)
    // As it was, so that a whole number is still read as one.
    case .number(let number):
      if let whole = Int64(exactly: number) {
        try box.encode(whole)
      } else {
        try box.encode(number)
      }
    case .text(let text): try box.encode(text)
    case .list(let list): try box.encode(list)
    case .fields(let fields): try box.encode(fields)
    }
  }

  func data(pretty: Bool = false) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = pretty ? [.sortedKeys, .prettyPrinted] : .sortedKeys
    return try encoder.encode(self)
  }

  /// With every list in one order, since a set is written in any.
  func sorted() -> Tree {
    switch self {
    case .list(let list): .list(list.map { $0.sorted() }.sorted { $0.text < $1.text })
    case .fields(let fields): .fields(fields.mapValues { $0.sorted() })
    default: self
    }
  }
  private var text: String { (try? data()).map { String(decoding: $0, as: UTF8.self) } ?? "" }

  subscript(_ name: String) -> Tree? {
    if case .fields(let fields) = self { fields[name] } else { nil }
  }

  /// One line for each field, with what kind of thing is in it.
  func shape(at path: String = "") -> Set<String> {
    switch self {
    case .nothing: ["\(path): nothing"]
    case .yesOrNo: ["\(path): yes or no"]
    case .number(let number): ["\(path): \(number == number.rounded() ? "whole number" : "number")"]
    case .text: ["\(path): text"]
    case .list(let list): Set(list.flatMap { $0.shape(at: path + "[]") })
    case .fields(let fields):
      Set(fields.flatMap { $1.shape(at: path.isEmpty ? $0 : "\(path).\($0)") })
    }
  }

  /// The same with one value broken, once for each value. `at` is where that was.
  func broken(at path: [String] = []) -> [(at: [String], tree: Tree)] {
    switch self {
    case .list(let list):
      list.indices.flatMap { index in
        list[index].broken(at: path + ["\(index)"]).map { at, tree in
          var list = list
          list[index] = tree
          return (at, .list(list))
        }
      }
    case .fields(let fields):
      fields.sorted { $0.key < $1.key }.flatMap { name, value in
        value.broken(at: path + [name]).map { at, tree in
          (at, .fields(fields.merging([name: tree]) { $1 }))
        }
      }
    default: [(path, .fields(["odd": .list([.nothing])]))]
    }
  }
}
