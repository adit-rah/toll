import Foundation

// Dusk turned off is the one stored value where a lossy default would be unsafe: an end read as
// missing would leave Dusk off for good. So any of its times that can't be read drops the whole
// entry (`lossyArray`), and Dusk is on: an unreadable file never means off (D141).

extension DuskOff {
  enum CodingKeys: String, CodingKey { case since, until, ended }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      since: try c.decode(Date.self, forKey: .since),
      until: try c.decodeIfPresent(Date.self, forKey: .until),
      ended: try c.decodeIfPresent(Date.self, forKey: .ended))
  }
}
