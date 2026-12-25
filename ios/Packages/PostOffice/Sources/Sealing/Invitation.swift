import Foundation
import Promises

/// What an invitation link carries. The window's look is in the address, so the page it opens can draw
/// it. Everything private is after `#`, which a browser never sends anywhere.
public struct Invitation: Sendable, Equatable {
  public var look: WindowLook
  public var name: String
  public var box: BoxAddress
  /// Good for the answer to this link and nothing after: the inviter cancels it on the first answer,
  /// or after 7 days.
  public var pass: WritePass
  public var timeZone: String?

  public init(look: WindowLook, name: String, box: BoxAddress, pass: WritePass, timeZone: String?) {
    self.look = look
    self.name = name
    self.box = box
    self.pass = pass
    self.timeZone = timeZone
  }

  private struct Private: Codable {
    var n: String
    var b: String
    var k: String
    var p: String
    var z: String?
  }

  /// `<base>/<window>/<shape>/<frame>#<private>`. The app's link handling matches the path only.
  public func link(from base: URL) throws -> URL {
    let hidden = try JSONEncoder().encode(
      Private(n: name, b: box.number, k: box.publicKey.urlSafe, p: pass.secret, z: timeZone))
    let path = base.appending(path: look.window.rawValue).appending(path: look.shape.rawValue)
      .appending(path: look.frame.rawValue)
    guard var parts = URLComponents(url: path, resolvingAgainstBaseURL: false) else {
      throw SealingError.cannotOpen
    }
    parts.fragment = hidden.urlSafe
    guard let url = parts.url else { throw SealingError.cannotOpen }
    return url
  }

  public init?(link: URL) {
    let path = link.pathComponents.suffix(3)
    guard path.count == 3,
      let shape = WindowLook.Shape(rawValue: path[path.index(path.startIndex, offsetBy: 1)]),
      let frame = WindowLook.Frame(rawValue: path[path.index(path.startIndex, offsetBy: 2)]),
      let fragment = URLComponents(url: link, resolvingAgainstBaseURL: false)?.fragment,
      let data = Data(urlSafe: fragment),
      let hidden = try? JSONDecoder().decode(Private.self, from: data),
      let key = Data(urlSafe: hidden.k), key.count == 32
    else { return nil }
    self.init(
      look: WindowLook(
        window: WindowID(rawValue: path[path.startIndex]), shape: shape, frame: frame),
      name: hidden.n, box: BoxAddress(number: hidden.b, publicKey: key),
      pass: WritePass(secret: hidden.p), timeZone: hidden.z)
  }
}
