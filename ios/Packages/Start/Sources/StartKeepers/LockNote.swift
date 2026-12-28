import Foundation

/// The one note when apps lock, made here: a soft low tone that dies away, as a WAV file in memory.
public enum LockNote {
  static let rate = 44_100
  static let seconds = 1.6
  private static let pitch = 392.0

  public static func wave() -> Data {
    let count = Int(Double(rate) * seconds)
    var samples = Data(capacity: count * 2)
    for index in 0..<count {
      let time = Double(index) / Double(rate)
      // A short rise, so it doesn't click, and an end that reaches silence.
      let rise = min(1, time / 0.02)
      let fall = exp(-3 * time) * min(1, (seconds - time) / 0.1)
      let tone = sin(2 * .pi * pitch * time) + 0.25 * sin(4 * .pi * pitch * time)
      samples.append(littleEndian: Int16((tone / 1.25 * rise * fall * 0.3 * 32_767).rounded()))
    }
    var file = Data("RIFF".utf8)
    file.append(littleEndian: UInt32(36 + samples.count))
    file.append(Data("WAVEfmt ".utf8))
    file.append(littleEndian: UInt32(16))
    // Plain samples, one channel, two bytes each.
    file.append(littleEndian: UInt16(1))
    file.append(littleEndian: UInt16(1))
    file.append(littleEndian: UInt32(rate))
    file.append(littleEndian: UInt32(rate * 2))
    file.append(littleEndian: UInt16(2))
    file.append(littleEndian: UInt16(16))
    file.append(Data("data".utf8))
    file.append(littleEndian: UInt32(samples.count))
    file.append(samples)
    return file
  }
}

extension Data {
  fileprivate mutating func append(littleEndian value: some FixedWidthInteger) {
    Swift.withUnsafeBytes(of: value.littleEndian) { append(Data($0)) }
  }
}
