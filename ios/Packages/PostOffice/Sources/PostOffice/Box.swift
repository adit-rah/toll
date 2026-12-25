import Foundation
import Promises
import Sealing

/// What this person's iPhones keep about their box. It's in the synced Keychain.
struct BoxState: Codable, Sendable {
  /// One thing still to be told to the server.
  struct Change: Codable, Sendable, Equatable {
    var pass: String
    var add: Bool
  }

  var keys: PhoneKeys
  /// The one iPhone that fetches and sends: the last one the person used for friends.
  var holder: String
  /// Hashes of the passes, as the server last had them.
  var passes: [String] = []
  var pending: [Change] = []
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

  /// What the passes should be: the server's, with what's still to be said.
  var allowed: [String] {
    pending.reduce(into: passes) { list, change in
      list.removeAll { $0 == change.pass }
      if change.add { list.append(change.pass) }
    }
  }

  mutating func allow(_ pass: String) {
    // A pass on its way out stays out.
    guard !allowed.contains(pass), !pending.contains(.init(pass: pass, add: false)) else { return }
    pending.append(.init(pass: pass, add: true))
  }

  /// Said even if this phone doesn't know the pass is there: when in doubt, removal wins.
  mutating func refuse(_ pass: String) {
    invitations = invitations.filter { $0.value != pass }
    pending.removeAll { $0.pass == pass }
    pending.append(.init(pass: pass, add: false))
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
