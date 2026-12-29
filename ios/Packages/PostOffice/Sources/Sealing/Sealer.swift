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
  /// It carries a time zone or a window that isn't one.
  case notPlain
}

/// One opened piece. It isn't to be believed until `Inbox` has checked who, when and whether before.
public struct Opened: Sendable, Equatable {
  /// The sender's public key, proven: only that phone and this one could have made the note.
  public let sender: Data
  public let id: Data
  /// The last day, counted from 1970 in UTC, on which it's taken.
  public let runsOut: Int
  /// The sender's own count of what they've written.
  public let order: UInt64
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
  private static let header = 32 + 32 + 16 + 4 + 8 + 1 + 1 + 2
  static let room = inside - header

  public static func day(_ date: Date) -> Int {
    Int((date.timeIntervalSince1970 / 86400).rounded(.down))
  }

  /// The day a seal carries, counted from noon to noon (UTC), so it can't tell a night's two halves
  /// apart.
  public static func noteDay(_ date: Date) -> Int {
    day(date.addingTimeInterval(-12 * 3600))
  }

  /// What's inside, as bytes. The same every time, so pieces sealed on different days still fit.
  public static func encode(_ content: NoteContent) throws -> Data {
    guard content.isPlain else { throw SealingError.notPlain }
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    return try encoder.encode(Envelope(note: content, reads: NoteContent.reads))
  }

  public static func pieces(of whole: Data) throws(SealingError) -> Int {
    let count = max(1, (whole.count + room - 1) / room)
    guard count <= Numbers.mostParts else { throw .tooLong }
    return count
  }

  public func seal(_ content: NoteContent, to receiver: Data, at now: Date) throws -> [SealedNote] {
    let whole = try Self.encode(content)
    let id = randomBytes(16)
    return try (0..<Self.pieces(of: whole)).map { part in
      // Only the first of a gift's pieces asks for a notification.
      SealedNote(
        bytes: try piece(part, of: whole, id: id, order: 0, to: receiver, at: now),
        shows: content.shows && part == 0)
    }
  }

  /// One piece, sealed now. The id stays the same however often it's sealed again.
  public func piece(
    _ part: Int, of whole: Data, id: Data, order: UInt64, to receiver: Data, at now: Date,
    lasting days: Int = Numbers.daysToLive
  ) throws -> Data {
    let data = Data(whole.dropFirst(part * Self.room).prefix(Self.room))
    let parts = try Self.pieces(of: whole)
    var body = id
    body += withUnsafeBytes(of: UInt32(clamping: Self.noteDay(now) + days).bigEndian) {
      Data($0)
    }
    body += withUnsafeBytes(of: order.bigEndian) { Data($0) }
    body += Data([UInt8(part), UInt8(parts), UInt8(data.count >> 8), UInt8(data.count & 0xff)])
    body += data
    body += Data(count: Self.room - data.count)
    return try box(body, to: receiver)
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

  /// Whether a note that can't be opened says a later version sealed it. Nothing proves it did, so
  /// no more than a few are ever kept.
  public static func isLater(_ note: Data) -> Bool {
    note.count == SealedNote.length && (note.first ?? 0) > version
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
      let part = Int(body[28])
      let parts = Int(body[29])
      let count = Int(body[30]) << 8 | Int(body[31])
      guard parts >= 1, parts <= Numbers.mostParts, part < parts, count <= Self.room else {
        throw SealingError.cannotOpen
      }
      return Opened(
        sender: sender, id: Data(body[0..<16]),
        runsOut: body[16..<20].reduce(0) { $0 << 8 | Int($1) },
        order: body[20..<28].reduce(0) { $0 << 8 | UInt64($1) },
        part: part, parts: parts, data: Data(body[32..<(32 + count)]))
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
