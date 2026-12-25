import Foundation
import Promises
import Sealing

/// The box as this person's iPhones last knew it. It's in the synced Keychain, where whichever iPhone
/// wrote last wins, so nothing that must hold is kept here: those are items of their own (`Items`).
struct BoxState: SharedByPhones, Sendable {
  enum CodingKeys: String, CodingKey, CaseIterable { case keys, holder, passes, version }
  static let whose: CodingKeys? = .keys
  var keys: PhoneKeys
  /// The iPhone that fetches and sends, as far as this copy knows: the server has the last word.
  /// Empty when it isn't known.
  var holder: String
  /// Hashes of the passes, as the server last had them.
  var passes: [String] = []
  /// Which state of the server's box `passes` is. Nought until the server has one.
  var version = 0

  /// Worked out from the signing key, so nobody else can ever claim it.
  var number: String {
    get throws { try keys.number }
  }
}

extension PhoneKeys {
  var number: String {
    get throws { Digest.data(try ownerKey()).prefix(16).urlSafe }
  }
}

/// What's this iPhone's own, and never synced.
struct Device: Codable, Sendable {
  var id = randomBytes(16).urlSafe
  /// Apple's two addresses for this phone.
  var alert: Data?
  var widget: Data?
  /// The server hasn't been told them yet.
  var untold = false
  /// The box this iPhone last used.
  var number: String?
  /// The box the server said another iPhone holds.
  var moved: String?
  /// Other boxes the server has said another iPhone holds, learned while asking to close them. One
  /// of them may be newer than the one in use here.
  var others: Set<String>?
  /// The boxes the person's newest word is to close, and since when. Choosing to use one here ends
  /// that. Kept here only, so nothing iCloud carries can change it.
  var closing: [String: Double]?

  /// Every box the server has said another iPhone holds.
  var elsewhere: Set<String> {
    (others ?? []).union([moved].compactMap(\.self))
  }

  /// What tells the server which iPhone is asking: a different one for every box, and never sent to
  /// a friend.
  func mark(for number: String) -> String {
    Digest.data(Data("\(id) \(number)".utf8)).prefix(16).urlSafe
  }
}

extension Post {
  static let boxName = "post.box"
  static let deviceName = "post.device"

  /// Every box's keys are kept under its own number too, so no iPhone's copy replaces another's. The
  /// newest box that isn't off is the one in use: a second one is only made by someone who chose to
  /// start fresh.
  func load() throws(PostError) -> BoxState? {
    let stored: BoxState?
    do { stored = try keys.load(BoxState.self, Self.boxName) } catch { throw .offline }
    var live: [(number: String, box: MadeKeys)] = []
    for (number, box) in try madeKeys() where try !isOff(number) { live.append((number, box)) }
    guard !live.isEmpty else { return stored }
    let mine = try knownDevice()
    let newest = live.max {
      ($0.box.made, $0.number == mine?.number ? 1 : 0, $0.number)
        < ($1.box.made, $1.number == mine?.number ? 1 : 0, $1.number)
    }
    guard let newest else { return stored }
    if let stored, (try? stored.number) == newest.number { return stored }
    return BoxState(keys: newest.box.keys, holder: "")
  }

  func save(_ state: BoxState) throws(PostError) {
    do { try keys.save(state, Self.boxName) } catch { throw .notSaved }
  }

  func device() throws(PostError) -> Device {
    do {
      if let device = try kept.load(Device.self, Self.deviceName) { return device }
    } catch { throw .offline }
    let new = Device()
    try save(new)
    return new
  }

  func save(_ device: Device) throws(PostError) {
    do { try kept.save(device, Self.deviceName) } catch { throw .notSaved }
  }

  /// What's there, without making one.
  func knownDevice() throws(PostError) -> Device? {
    do { return try kept.load(Device.self, Self.deviceName) } catch { throw .offline }
  }

  func holds(_ state: BoxState) throws(PostError) -> Bool {
    let mine = try device()
    guard try !mine.elsewhere.contains(number(of: state)) else { return false }
    return state.holder.isEmpty || state.holder == mine.id
  }

  func number(of state: BoxState) throws(PostError) -> String {
    do { return try state.number } catch { throw .offline }
  }
}
