import Foundation
import Promises
import Sealing

// Each friend, removal, link, box's keys and turning off is one item in the synced Keychain. iCloud
// brings two iPhones' items together, so none is lost to the other's older list. Nothing here is taken
// back: a removal or a turning off, once written, wins over everything.

struct MadeKeys: Codable, Sendable {
  var keys: PhoneKeys
  var made: Double
}

/// A pass that's never good again.
struct Removal: Codable, Sendable {
  /// The server has answered for it.
  var heard = false
  /// For a link's pass, the day the link would have ended by itself. Nil for a person's.
  var ends: Int?
  /// The link was ended because someone was removed.
  var voided = false
}

/// A link waiting for an answer, named by its secret.
struct Link: Codable, Sendable {
  var pass: String
  /// The first day it's no longer good.
  var ends: Int
}

extension Post {
  private static let keysName = "post.keys."
  private static let offName = "post.off."
  private static let removedName = "post.removed."
  private static let friendName = "post.friend."
  private static let linkName = "post.link."

  private func names(_ prefix: String) throws(PostError) -> [String] {
    do {
      return try keys.names(startingWith: prefix).map { String($0.dropFirst(prefix.count)) }
    } catch { throw .offline }
  }

  private func items<Value: Decodable>(_ type: Value.Type, _ prefix: String)
    throws(PostError) -> [String: Value]
  {
    var found: [String: Value] = [:]
    for name in try names(prefix) {
      do { found[name] = try keys.load(type, prefix + name) } catch { throw .offline }
    }
    return found
  }

  private func put(_ value: some Encodable, _ name: String) throws(PostError) {
    do { try keys.save(value, name) } catch { throw .notSaved }
  }

  private func erase(_ name: String) throws(PostError) {
    do { try keys.write(nil, to: name) } catch { throw .notSaved }
  }

  func madeKeys() throws(PostError) -> [String: MadeKeys] {
    try items(MadeKeys.self, Self.keysName)
  }

  func keep(_ made: PhoneKeys) throws(PostError) {
    let number: String
    do { number = try made.number } catch { throw .offline }
    try put(MadeKeys(keys: made, made: now().timeIntervalSince1970), Self.keysName + number)
  }

  // MARK: off

  func isOff(_ number: String) throws(PostError) -> Bool {
    do { return try keys.read(Self.offName + number) != nil } catch { throw .offline }
  }

  func isOff(_ state: BoxState) throws(PostError) -> Bool { try isOff(number(of: state)) }

  func turnOff(_ number: String) throws(PostError) {
    try put(true, Self.offName + number)
  }

  /// What the server has closed is gone from here too. The mark that it's off stays.
  func forgetBox(_ number: String) throws(PostError) {
    for prefix in [Self.friendName, Self.linkName] {
      for name in try names(prefix + number + ".") { try erase(prefix + number + "." + name) }
    }
    try erase(Self.keysName + number)
  }

  // MARK: passes

  func removals() throws(PostError) -> [String: Removal] {
    try items(Removal.self, Self.removedName)
  }

  /// The first word on a pass stands, but once the server has heard it stays heard.
  func remove(_ hash: String, ends: Int? = nil, voided: Bool = false, heard: Bool = false)
    throws(PostError)
  {
    var removal =
      try removals()[hash] ?? Removal(heard: heard, ends: ends, voided: voided)
    removal.heard = removal.heard || heard
    try put(removal, Self.removedName + hash)
  }

  func addFriend(_ hash: String, to state: BoxState) throws(PostError) {
    try put(true, Self.friendName + number(of: state) + "." + hash)
  }

  func links(_ state: BoxState) throws(PostError) -> [String: Link] {
    try items(Link.self, Self.linkName + number(of: state) + ".")
  }

  func add(_ link: Link, answer: String, to state: BoxState) throws(PostError) {
    try put(link, Self.linkName + number(of: state) + "." + answer)
  }

  /// What the passes should be: what the server had, and every friend since. Never one that's been
  /// removed, nor a link's that has ended.
  func allowed(_ state: BoxState) throws(PostError) -> [String] {
    let removed = try removals()
    let ended = Set(try links(state).values.filter { $0.ends <= today }.map(\.pass))
    let friends = try names(Self.friendName + number(of: state) + ".")
    return (state.passes + friends.filter { !state.passes.contains($0) })
      .filter { removed[$0] == nil && !ended.contains($0) }
  }

  /// The secrets of the links still waiting.
  func invited(_ state: BoxState) throws(PostError) -> Set<String> {
    let removed = try removals()
    return Set(
      try links(state).filter { $0.value.ends > today && removed[$0.value.pass] == nil }.keys)
  }

  /// The secrets of the links ended by a removal.
  func voided(_ state: BoxState) throws(PostError) -> Set<String> {
    let removed = try removals()
    return Set(try links(state).filter { removed[$0.value.pass]?.voided == true }.keys)
  }
}
