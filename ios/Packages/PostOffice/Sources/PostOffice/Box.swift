import Foundation
import Promises
import Sealing

/// The box as this person's iPhones last knew it. It's in the synced Keychain, where whichever iPhone
/// wrote last wins, so nothing that must hold is kept here: those are items of their own (`Items`).
struct BoxState: Codable, Sendable {
  var keys: PhoneKeys
  /// The one iPhone that fetches and sends: the last one the person used for friends.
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
}

extension Post {
  static let boxName = "post.box"
  static let deviceName = "post.device"

  /// Every box's keys are kept under its own number too, so an iPhone that made new ones before
  /// iCloud brought the old replaces nothing. The oldest box that isn't off is the one in use.
  func load() throws(PostError) -> BoxState? {
    let stored: BoxState?
    do { stored = try keys.load(BoxState.self, Self.boxName) } catch { throw .offline }
    var live: [(number: String, box: MadeKeys)] = []
    for (number, box) in try madeKeys() where try !isOff(number) { live.append((number, box)) }
    guard !live.isEmpty else { return stored }
    let mine = try device()
    let first = live.min {
      ($0.box.made, $0.number == mine.number ? 0 : 1, $0.number)
        < ($1.box.made, $1.number == mine.number ? 0 : 1, $1.number)
    }
    guard let first else { return stored }
    if let stored, (try? stored.number) == first.number { return stored }
    return BoxState(keys: first.box.keys, holder: mine.id)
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
    let number = try number(of: state)
    guard state.holder != mine.id || mine.number != number else { return }
    mine.untold = mine.untold || state.holder != mine.id
    mine.number = number
    try save(mine)
    state.holder = mine.id
    try save(state)
  }

  func number(of state: BoxState) throws(PostError) -> String {
    do { return try state.number } catch { throw .offline }
  }
}
