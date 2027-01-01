import Foundation

/// The colors of one hour. Five are named, and any other hour is a mix of them, the same mix the window
/// makes of its sky, so a page and its view are always in the same light.
public struct Hour: Sendable, Hashable {
  /// The page of an hour, whichever view someone has.
  public let ground: RGB
  public let text: RGB
  public let secondText: RGB
  public let line: RGB
  public let block: RGB
  public let mainButton: RGB
  public let onMainButton: RGB
  /// The air over a page for reading, at its top edge.
  public let sky: RGB

  public static let evening = Hour(
    ground: 0x191730, second: 0xb9b6d2, line: 0.13, block: 0.10, sky: 0x1d2a52)
  /// Close to the lock.
  public static let late = Hour(
    ground: 0x0b0b1e, second: 0xaeb0cd, line: 0.12, block: 0.10, sky: 0x0f1534)
  public static let dawn = Hour(
    ground: 0x3a4059, second: 0xe1e5f3, line: 0.20, block: 0.15, sky: 0x5f7fae)
  public static let day = Hour(
    ground: 0x37445e, second: 0xe1e5f3, line: 0.20, block: 0.15, sky: 0x86b0d6)
  /// From the lock to the unlock: dim, and nothing white.
  public static let locked = Hour(
    ground: RGB(0x060714), text: RGB(0xdde3f5), secondText: RGB(0xa9b0c8),
    line: RGB(0xd5dcf2, alpha: 0.13), block: RGB(0xbecaf0, alpha: 0.10),
    mainButton: RGB(0x8590b6), onMainButton: RGB(0x070a18), sky: RGB(0x070a1d))

  public static let named = [evening, late, locked, dawn, day]

  /// 0 is the start of the evening, 1 just before the lock.
  public static func evening(_ gone: Double) -> Hour { evening.mixed(late, min(1, max(0, gone))) }

  /// So much of each, for a moment between them.
  public static func mixed(_ parts: [(hour: Hour, share: Double)]) -> Hour? {
    var all = 0.0
    return parts.reduce(nil as Hour?) { mix, part in
      all += part.share
      return all > 0 ? mix?.mixed(part.hour, part.share / all) ?? part.hour : mix
    }
  }

  private func mixed(_ other: Hour, _ share: Double) -> Hour {
    func part(_ path: KeyPath<Hour, RGB>) -> RGB {
      self[keyPath: path].mixed(other[keyPath: path], share)
    }
    return Hour(
      ground: part(\.ground), text: part(\.text), secondText: part(\.secondText),
      line: part(\.line), block: part(\.block), mainButton: part(\.mainButton),
      onMainButton: part(\.onMainButton), sky: part(\.sky))
  }

  private init(
    ground: RGB, text: RGB, secondText: RGB, line: RGB, block: RGB, mainButton: RGB,
    onMainButton: RGB, sky: RGB
  ) {
    (self.ground, self.text, self.secondText) = (ground, text, secondText)
    (self.line, self.block) = (line, block)
    (self.mainButton, self.onMainButton, self.sky) = (mainButton, onMainButton, sky)
  }

  private init(ground: UInt32, second: UInt32, line: Double, block: Double, sky: UInt32) {
    self.init(
      ground: RGB(ground), text: Colors.text, secondText: RGB(second),
      line: Colors.text.opacity(line), block: Colors.text.opacity(block),
      mainButton: Colors.mainButton, onMainButton: Colors.onMainButton, sky: RGB(sky))
  }
}
