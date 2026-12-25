import Foundation
import Promises

/// How an `Invitation` is written into a link, and read out of one.
extension Invitation {
  private struct Private: Codable {
    var b: String
    var k: String
    var p: String
    var z: String?
    var s: String
  }

  /// `<base>/<window>/<shape>/<frame>#<private>`. The app's link handling matches the path only.
  public func link(from base: URL) throws -> URL {
    let hidden = try JSONEncoder().encode(
      Private(
        b: box.number, k: box.publicKey.urlSafe, p: pass.secret, z: timeZone, s: answer))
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
      let key = Data(urlSafe: hidden.k), key.count == 32,
      Plain.window(path[path.startIndex]), Plain.zone(hidden.z),
      Plain.box(BoxAddress(number: hidden.b, publicKey: key)),
      Plain.pass(WritePass(secret: hidden.p)), Plain.answer(hidden.s)
    else { return nil }
    self.init(
      look: WindowLook(
        window: WindowID(rawValue: path[path.startIndex]), shape: shape, frame: frame),
      box: BoxAddress(number: hidden.b, publicKey: key),
      pass: WritePass(secret: hidden.p), timeZone: hidden.z, answer: hidden.s)
  }
}
