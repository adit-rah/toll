import Foundation

/// iPhone writes when and on what a file was made into it. Both kinds are cleared here, in place or
/// by leaving the part out, and a file that can't be read this way isn't shared.
extension ShareCut {
  /// Only the chunks that draw the picture. Nil when it isn't a whole PNG.
  public static func stripped(png: Data) -> Data? {
    let bytes = [UInt8](png)
    let signature: [UInt8] = [137, 80, 78, 71, 13, 10, 26, 10]
    guard bytes.starts(with: signature) else { return nil }
    let drawing: Set = ["IHDR", "PLTE", "IDAT", "IEND", "sRGB", "gAMA", "cHRM", "iCCP", "tRNS"]
    var kept = signature
    var at = signature.count
    while at + 12 <= bytes.count {
      let end = at + 12 + number(bytes, at)
      guard end <= bytes.count else { return nil }
      let name = String(decoding: bytes[at + 4..<at + 8], as: UTF8.self)
      if drawing.contains(name) { kept += bytes[at..<end] }
      if name == "IEND" { return Data(kept) }
      at = end
    }
    return nil
  }

  /// The same length, so nothing that points into the film moves: the times in its headers are
  /// zeroed, and anything that describes it is blanked.
  public static func stripped(mp4: Data) -> Data? {
    var bytes = [UInt8](mp4)
    guard blank(&bytes, 0..<bytes.count) else { return nil }
    return Data(bytes)
  }

  private static func blank(_ bytes: inout [UInt8], _ range: Range<Int>) -> Bool {
    var at = range.lowerBound
    while at < range.upperBound {
      guard at + 8 <= range.upperBound else { return false }
      var size = number(bytes, at)
      var header = 8
      if size == 1, at + 16 <= range.upperBound {
        size = number(bytes, at + 8) << 32 | number(bytes, at + 12)
        header = 16
      } else if size == 0 {
        size = range.upperBound - at
      }
      guard size >= header, size <= range.upperBound - at else { return false }
      let body = at + header..<at + size
      switch String(decoding: bytes[at + 4..<at + 8], as: UTF8.self) {
      case "moov", "trak", "mdia":
        guard blank(&bytes, body) else { return false }
      case "mvhd", "tkhd", "mdhd":
        // A version and 3 flags, then the two times.
        let length = body.isEmpty || bytes[body.lowerBound] == 0 ? 8 : 16
        guard body.count >= 4 + length else { return false }
        zero(&bytes, body.lowerBound + 4..<body.lowerBound + 4 + length)
      case "udta", "meta", "uuid":
        bytes.replaceSubrange(at + 4..<at + 8, with: Array("free".utf8))
        zero(&bytes, body)
      default: break
      }
      at += size
    }
    return true
  }

  private static func zero(_ bytes: inout [UInt8], _ range: Range<Int>) {
    bytes.replaceSubrange(range, with: repeatElement(0, count: range.count))
  }

  private static func number(_ bytes: [UInt8], _ at: Int) -> Int {
    bytes[at..<at + 4].reduce(0) { $0 << 8 | Int($1) }
  }
}
