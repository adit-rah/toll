import Foundation
import Promises
import Sealing

// Each friend, removal, link, box's keys and turning off is one item in the synced Keychain, written by
// the iPhone that holds the box. iCloud brings them in any order, so none may be lost to an older
// list: a removal or a turning off, once written, wins over everything.

struct MadeKeys: SharedByPhones, Sendable {
  enum CodingKeys: String, CodingKey, CaseIterable { case keys, made, maker }
  static let whose: CodingKeys? = .keys
  var keys: PhoneKeys
  var made: Double
  /// The iPhone that made them.
  var maker: String
}

/// A pass that's never good again.
struct Removal: SharedByPhones, Sendable {
  enum CodingKeys: String, CodingKey, CaseIterable { case heard, ends, keepsLinks }
  static let whose: CodingKeys? = nil
  /// The server has answered for it.
  var heard = false
  /// For a link's pass, the day the link would have ended by itself. Nil for a person's.
  var ends: Int?
  /// Nobody chose to remove this person, so waiting links stand.
  var keepsLinks: Bool?
}

/// A link waiting for an answer, named by its secret.
struct Link: SharedByPhones, Sendable {
  enum CodingKeys: String, CodingKey, CaseIterable { case pass, ends, maker, known }
  static let whose: CodingKeys? = .pass
  var pass: String
  /// The first day it's no longer good.
  var ends: Int
  /// The iPhone that made it, and how many people had been removed by then.
  var maker: String
  var known: Int
}

extension Post {
  private static let keysName = "post.keys."
  private static let offName = "post.off."
  private static let closingName = "post.closing."
  private static let removedName = "post.removed."
  private static let friendName = "post.friend."
  private static let linkName = "post.link."

  private func names(_ prefix: String) throws(PostError) -> [String] {
    do {
      return try keys.names(startingWith: prefix).map { String($0.dropFirst(prefix.count)) }
    } catch { throw .offline }
  }

  /// An item that can't be read costs that item and no other: it's `instead`, or left out.
  private func items<Value: Decodable>(
    _ type: Value.Type, _ prefix: String, instead: Value? = nil
  ) throws(PostError) -> [String: Value] {
    var found: [String: Value] = [:]
    for name in try names(prefix) {
      let data: Data?
      do { data = try keys.read(prefix + name) } catch { throw .offline }
      found[name] = data.flatMap { (try? JSONDecoder().decode(type, from: $0)) ?? instead }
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
    let box = MadeKeys(keys: made, made: now().timeIntervalSince1970, maker: try device().id)
    try put(box, Self.keysName + number)
  }

  /// The boxes that friends, links and removals are kept for.
  func named() throws(PostError) -> Set<String> {
    var numbers: Set<String> = []
    for prefix in [Self.friendName, Self.linkName, Self.removedName] {
      for name in try names(prefix) {
        if let number = name.split(separator: ".").first { numbers.insert(String(number)) }
      }
    }
    return numbers
  }

  // MARK: off

  /// Off everywhere, or to be closed. One to be closed that another iPhone is known to hold is still
  /// the box that's there. That it's closing is written twice, so that nothing more is sent even if
  /// one of the two can't be written. Only this iPhone's own copy is ever asked about later.
  func isOff(_ number: String) throws(PostError) -> Bool {
    if try isMarkedOff(number) { return true }
    let mine = try knownDevice()
    if mine?.elsewhere.contains(number) == true { return false }
    if mine?.closing?[number] != nil { return true }
    guard let name = try closingName(number) else { return false }
    do { return try keys.read(name) != nil } catch { throw .offline }
  }

  /// Off everywhere, on the server's word.
  func isMarkedOff(_ number: String) throws(PostError) -> Bool {
    do { return try keys.read(Self.offName + number) != nil } catch { throw .offline }
  }

  /// Named for this iPhone, so it means nothing on another that iCloud brings it to.
  private func closingName(_ number: String) throws(PostError) -> String? {
    try knownDevice().map { Self.closingName + $0.id + "." + number }
  }

  func startClosing(_ number: String) throws(PostError) {
    var mine = try device()
    // Nothing is sent for a box another iPhone holds, so nothing beside the keys has to stop it.
    if !mine.elsewhere.contains(number) { try put(true, Self.closingName + mine.id + "." + number) }
    guard mine.closing?[number] == nil else { return }
    var closing = mine.closing ?? [:]
    closing[number] = now().timeIntervalSince1970
    mine.closing = closing
    try save(mine)
  }

  func unmarkClosing(_ number: String) throws(PostError) {
    if let name = try closingName(number) { try erase(name) }
  }

  func stopClosing(_ number: String) throws(PostError) {
    try unmarkClosing(number)
    guard var mine = try knownDevice(), mine.closing?[number] != nil else { return }
    mine.closing?[number] = nil
    try save(mine)
  }

  /// The person's newest word on this box, "use it here". It ends the wish to close it, and no other.
  func choose(_ number: String) throws(PostError) {
    // The copy beside the keys goes first: stopped after it, nothing has been chosen yet. The rest is
    // one write, so a box is never both chosen and to be closed.
    try unmarkClosing(number)
    var mine = try device()
    mine.number = number
    mine.closing?[number] = nil
    try save(mine)
  }

  func isOff(_ state: BoxState) throws(PostError) -> Bool { try isOff(number(of: state)) }

  func turnOff(_ number: String) throws(PostError) {
    try put(true, Self.offName + number)
  }

  /// What the server has closed is gone from here too. The mark that it's off stays.
  func forgetBox(_ number: String) throws(PostError) {
    for prefix in [Self.friendName, Self.linkName, Self.removedName] {
      for name in try names(prefix + number + ".") { try erase(prefix + number + "." + name) }
    }
    try erase(Self.keysName + number)
  }

  // MARK: passes

  func removals(_ state: BoxState) throws(PostError) -> [String: Removal] {
    // One that can't be read is still a removal: someone taken down never comes back by a fault.
    try items(Removal.self, Self.removedName + number(of: state) + ".", instead: Removal())
  }

  /// The first word on a pass stands, but once the server has heard it stays heard, and a removal by
  /// choice ends links even after one that didn't. What was remembered about them is erased.
  func remove(
    _ hash: String, from state: BoxState, ends: Int? = nil, heard: Bool = false,
    keepsLinks: Bool? = nil
  ) throws(PostError) {
    var removal =
      try removals(state)[hash] ?? Removal(heard: heard, ends: ends, keepsLinks: keepsLinks)
    removal.heard = removal.heard || heard
    if keepsLinks == false { removal.keepsLinks = false }
    try put(removal, Self.removedName + number(of: state) + "." + hash)
    if try about(hash, of: state) != nil { try addFriend(hash, to: state) }
  }

  func addFriend(_ hash: String, to state: BoxState) throws(PostError) {
    try put(true, Self.friendName + number(of: state) + "." + hash)
  }

  func keep(about: Data, _ hash: String, of state: BoxState) throws(PostError) {
    try put(about, Self.friendName + number(of: state) + "." + hash)
  }

  /// Nil for a friend nothing is remembered about, whose item only says so.
  private func about(_ hash: String, of state: BoxState) throws(PostError) -> Data? {
    let item: Data?
    do { item = try keys.read(Self.friendName + number(of: state) + "." + hash) } catch {
      throw .offline
    }
    return item.flatMap { try? JSONDecoder().decode(Data.self, from: $0) }
  }

  func abouts(_ state: BoxState) throws(PostError) -> [Data] {
    let removed = try removals(state)
    var found: [Data] = []
    for hash in try names(Self.friendName + number(of: state) + ".") where removed[hash] == nil {
      if let one = try about(hash, of: state) { found.append(one) }
    }
    return found
  }

  func links(_ state: BoxState) throws(PostError) -> [String: Link] {
    try items(Link.self, Self.linkName + number(of: state) + ".")
  }

  func add(_ link: Link, answer: String, to state: BoxState) throws(PostError) {
    try put(link, Self.linkName + number(of: state) + "." + answer)
  }

  func people(_ removals: [String: Removal]) -> Int {
    removals.values.count { $0.ends == nil && $0.keepsLinks != true }
  }

  /// The secrets of the links made before someone was removed, who may hold any of them.
  func voided(_ state: BoxState) throws(PostError) -> Set<String> {
    let removed = people(try removals(state))
    return Set(try links(state).filter { $0.value.known < removed }.keys)
  }

  /// Cancels the passes of links that are over: voided, made by another iPhone, or all of them when
  /// Friends has just moved here. What was already answered is still heard.
  func endLinks(_ state: BoxState, all: Bool = false) throws(PostError) {
    let removals = try removals(state)
    let voided = try voided(state)
    let me = try device().id
    for (answer, link) in try links(state)
    where removals[link.pass] == nil && link.ends > today
      && (all || link.maker != me || voided.contains(answer))
    {
      try remove(link.pass, from: state, ends: link.ends)
    }
  }

  /// What the passes should be: what the server had, and every friend since. Never one that's been
  /// removed, nor a link's that has ended.
  func allowed(_ state: BoxState) throws(PostError) -> [String] {
    let removed = try removals(state)
    let ended = Set(try links(state).values.filter { $0.ends <= today }.map(\.pass))
    let friends = try names(Self.friendName + number(of: state) + ".")
    return (state.passes + friends.filter { !state.passes.contains($0) })
      .filter { removed[$0] == nil && !ended.contains($0) }
  }

  /// The secrets of the links that an answer sent on `day` can still answer. When it was sent is what
  /// counts, with room for a friend's clock and for time zones, not when this phone looks.
  func invited(_ state: BoxState, sent day: Int) throws(PostError) -> Set<String> {
    let voided = try voided(state)
    return Set(
      try links(state).filter { day < $0.value.ends + Numbers.linkRoom && !voided.contains($0.key) }
        .keys)
  }

  /// Links nobody has been told are over.
  func waiting(_ state: BoxState) throws(PostError) -> Int {
    let removed = try removals(state)
    return try links(state).values.count { $0.ends > today && removed[$0.pass] == nil }
  }
}
