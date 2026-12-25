import Foundation
import Promises

#if canImport(CryptoKit)
  import CryptoKit
#else
  import Crypto
#endif

public enum SealingError: Error, Equatable {
  /// Not for this phone, or changed on the way. Which of the two can't be told.
  case cannotOpen
  case tooLong
}

/// One opened piece. It isn't to be believed until `Inbox` has checked who, when and whether before.
public struct Opened: Sendable, Equatable {
  /// The sender's public key, proven: only that phone and this one could have made the note.
  public let sender: Data
  public let id: Data
  /// The last day, counted from 1970 in UTC, on which it's taken.
  public let runsOut: Int
  let part: Int
  let parts: Int
  let data: Data
}

/// Seals and opens notes. Every sealed note is 1,024 bytes of the same shape:
///
///     1 version · 32 a key made for this note alone · 975 sealed · 16 the seal's check
///
/// The key for the seal comes from the one-off key and the receiver's, so nothing outside the seal says
/// who sent it. Inside: the sender's key, and a proof made from both phones' own keys.
public struct Sealer: Sendable {
  let keys: PhoneKeys

  public init(_ keys: PhoneKeys) { self.keys = keys }

  private static let version: UInt8 = 1
  private static let inside = SealedNote.length - 1 - 32 - 16
  private static let header = 32 + 32 + 16 + 4 + 1 + 1 + 2
  static let room = inside - header

  public static func day(_ date: Date) -> Int {
    Int((date.timeIntervalSince1970 / 86400).rounded(.down))
  }

  public func seal(_ content: NoteContent, to receiver: Data, at now: Date) throws -> [SealedNote] {
    let whole = try JSONEncoder().encode(content)
    let parts = max(1, (whole.count + Self.room - 1) / Self.room)
    guard parts <= Numbers.mostParts else { throw SealingError.tooLong }
    let id = randomBytes(16)
    let runsOut = Self.day(now) + Numbers.daysToLive
    return try (0..<parts).map { part in
      let data = Data(whole.dropFirst(part * Self.room).prefix(Self.room))
      var body = id
      body.append(contentsOf: withUnsafeBytes(of: UInt32(clamping: runsOut).bigEndian, Array.init))
      body.append(contentsOf: [
        UInt8(part), UInt8(parts), UInt8(data.count >> 8), UInt8(data.count & 0xff),
      ])
      body.append(data)
      body.append(Data(count: Self.room - data.count))
      // Only the first of a gift's pieces asks for a notification.
      return SealedNote(bytes: try box(body, to: receiver), shows: content.shows && part == 0)
    }
  }

  private func box(_ body: Data, to receiver: Data) throws -> Data {
    let theirs = try Curve25519.KeyAgreement.PublicKey(rawRepresentation: receiver)
    let once = Curve25519.KeyAgreement.PrivateKey()
    let onceKey = once.publicKey.rawRepresentation
    let mine = try keys.publicKey()
    let proof = HMAC<SHA256>.authenticationCode(
      for: mine + body,
      using: try pairKey(with: theirs, salt: onceKey, from: mine, to: receiver))
    let seal = try ChaChaPoly.seal(
      mine + Data(proof) + body,
      using: try sealKey(once.sharedSecretFromKeyAgreement(with: theirs), onceKey, receiver),
      // The key is used for this note and no other.
      nonce: ChaChaPoly.Nonce(data: Data(count: 12)),
      authenticating: Data([Self.version]) + onceKey)
    return Data([Self.version]) + onceKey + seal.ciphertext + seal.tag
  }

  public func open(_ note: SealedNote) throws(SealingError) -> Opened {
    do {
      let bytes = Data(note.bytes)
      guard bytes.count == SealedNote.length, bytes[0] == Self.version else {
        throw SealingError.cannotOpen
      }
      let onceKey = Data(bytes[1..<33])
      let mine = try keys.agreementKey()
      let myKey = mine.publicKey.rawRepresentation
      let secret = try mine.sharedSecretFromKeyAgreement(
        with: Curve25519.KeyAgreement.PublicKey(rawRepresentation: onceKey))
      let seal = try ChaChaPoly.SealedBox(
        nonce: ChaChaPoly.Nonce(data: Data(count: 12)),
        ciphertext: bytes[33..<(bytes.count - 16)], tag: bytes.suffix(16))
      let plain = Data(
        try ChaChaPoly.open(
          seal, using: sealKey(secret, onceKey, myKey),
          authenticating: Data([Self.version]) + onceKey))
      let sender = Data(plain[0..<32])
      let proof = Data(plain[32..<64])
      let body = Data(plain[64...])
      let key = try pairKey(
        with: Curve25519.KeyAgreement.PublicKey(rawRepresentation: sender), salt: onceKey,
        from: sender, to: myKey)
      guard HMAC<SHA256>.isValidAuthenticationCode(proof, authenticating: sender + body, using: key)
      else {
        throw SealingError.cannotOpen
      }
      let part = Int(body[20])
      let parts = Int(body[21])
      let count = Int(body[22]) << 8 | Int(body[23])
      guard parts >= 1, parts <= Numbers.mostParts, part < parts, count <= Self.room else {
        throw SealingError.cannotOpen
      }
      return Opened(
        sender: sender, id: Data(body[0..<16]),
        runsOut: body[16..<20].reduce(0) { $0 << 8 | Int($1) },
        part: part, parts: parts, data: Data(body[24..<(24 + count)]))
    } catch {
      throw .cannotOpen
    }
  }

  private func sealKey(_ secret: SharedSecret, _ onceKey: Data, _ receiver: Data) -> SymmetricKey {
    secret.hkdfDerivedSymmetricKey(
      using: SHA256.self, salt: Data("note".utf8), sharedInfo: onceKey + receiver,
      outputByteCount: 32)
  }

  /// Only the two phones can make this. The direction is in it, so a note can't be turned back.
  private func pairKey(
    with other: Curve25519.KeyAgreement.PublicKey, salt: Data, from sender: Data, to receiver: Data
  ) throws -> SymmetricKey {
    try keys.agreementKey().sharedSecretFromKeyAgreement(with: other).hkdfDerivedSymmetricKey(
      using: SHA256.self, salt: salt, sharedInfo: sender + receiver, outputByteCount: 32)
  }
}
