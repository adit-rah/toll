import Foundation

// The subscription Dusk last heard of (D163). Its end is what identifies it: without a readable
// `until` it's dropped, and the next check of StoreKit writes it again.

extension Subscription {
  enum CodingKeys: String, CodingKey { case status, until, renews, ended, seen, seenBoot, signed }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      status: c.lossy(.status, or: .active), until: try c.decode(Date.self, forKey: .until),
      renews: c.lossy(.renews, or: true), ended: c.lossy(.ended), seen: c.lossy(.seen),
      seenBoot: c.lossy(.seenBoot), signed: c.lossy(.signed))
  }
}

extension Subscription.Status {
  /// A status from a newer build reads as Apple's word that it's paid through `until`: never off
  /// on a word this build can't read, and the date and the grace still bound it.
  public init(from decoder: Decoder) throws {
    self = try decoder.raw(or: .active)
  }
}
