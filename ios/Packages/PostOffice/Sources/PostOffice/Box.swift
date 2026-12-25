import Foundation
import Promises
import Sealing

/// What this person's iPhones keep about their box. It's in the synced Keychain. Cancelled passes
/// are kept beside it, one item each.
struct BoxState: Codable, Sendable {
  var keys: PhoneKeys
  /// The one iPhone that fetches and sends: the last one the person used for friends.
  var holder: String
  /// Hashes of the passes, as the server last had them.
  var passes: [String] = []
  /// Passes it's still to be told of.
  var pending: [String] = []
  /// Links waiting for an answer: each one's secret, and its pass's hash.
  var invitations: [String: String] = [:]
  /// Which state of the server's box `passes` is. Nought until the server has one.
  var version = 0
  /// Friends is off and the server hasn't heard yet.
  var closing = false

  /// Worked out from the signing key, so nobody else can ever claim it.
  var number: String {
    get throws { Digest.data(try keys.ownerKey()).prefix(16).urlSafe }
  }

  /// What the passes should be. A cancelled one is never among them, whichever list had it.
  func allowed(without cancelled: Set<String>) -> [String] {
    (passes + pending.filter { !passes.contains($0) }).filter { !cancelled.contains($0) }
  }
}

/// Passes that are never good again. Each is its own Keychain item, so when iCloud brings two
/// iPhones' lists together every cancelling is in both, and no older list can undo one.
struct Cancelled: Sendable {
  var all: Set<String> = []
  /// Those the server hasn't answered for yet.
  var unheard: [String] = []
}

/// What's this iPhone's own, and never synced.
struct Device: Codable, Sendable {
  var id = randomBytes(16).urlSafe
  /// Apple's two addresses for this phone.
  var alert: Data?
  var widget: Data?
  /// The server hasn't been told them yet.
  var untold = false
}

extension Post {
  static let boxName = "post.box"
  static let deviceName = "post.device"

  func load() throws(PostError) -> BoxState? {
    do { return try keys.load(BoxState.self, Self.boxName) } catch { throw .offline }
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

  private static let cancelledName = "post.removed."

  func cancelled() throws(PostError) -> Cancelled {
    do {
      var found = Cancelled()
      for name in try keys.names(startingWith: Self.cancelledName) {
        let hash = String(name.dropFirst(Self.cancelledName.count))
        found.all.insert(hash)
        if try keys.read(name) == Data([0]) { found.unheard.append(hash) }
      }
      return found
    } catch { throw .offline }
  }

  /// `heard` is whether the server has it. Once heard, it stays heard.
  func cancel(_ hash: String, heard: Bool) throws(PostError) {
    let name = Self.cancelledName + hash
    do {
      if !heard, try keys.read(name) != nil { return }
      try keys.write(Data([heard ? 1 : 0]), to: name)
    } catch { throw .notSaved }
  }

  func forgetCancelled() throws(PostError) {
    do {
      for name in try keys.names(startingWith: Self.cancelledName) {
        try keys.write(nil, to: name)
      }
    } catch { throw .notSaved }
  }

  func holds(_ state: BoxState) throws(PostError) -> Bool { try state.holder == device().id }

  /// The person is using friends on this phone, so it's the one that holds the box now.
  func takeOver(_ state: inout BoxState) throws(PostError) {
    var mine = try device()
    guard state.holder != mine.id else { return }
    mine.untold = true
    try save(mine)
    state.holder = mine.id
    try save(state)
  }
}
