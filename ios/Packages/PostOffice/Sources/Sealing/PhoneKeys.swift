import Foundation

#if canImport(CryptoKit)
  import CryptoKit
#else
  import Crypto
#endif

/// This phone's two keys, made here and kept in the Keychain. Friends are given the public half of the
/// first, to seal notes to this phone. The server is given the public half of the second, so only this
/// phone can open, empty and close its box. Neither can be worked out from the other.
public struct PhoneKeys: Codable, Sendable, Equatable {
  let agreement: Data
  let signing: Data

  public init() {
    agreement = Curve25519.KeyAgreement.PrivateKey().rawRepresentation
    signing = Curve25519.Signing.PrivateKey().rawRepresentation
  }

  func agreementKey() throws -> Curve25519.KeyAgreement.PrivateKey {
    try Curve25519.KeyAgreement.PrivateKey(rawRepresentation: agreement)
  }

  func signingKey() throws -> Curve25519.Signing.PrivateKey {
    try Curve25519.Signing.PrivateKey(rawRepresentation: signing)
  }

  /// What friends seal to.
  public func publicKey() throws -> Data { try agreementKey().publicKey.rawRepresentation }
  /// What the server checks signatures with.
  public func ownerKey() throws -> Data { try signingKey().publicKey.rawRepresentation }
  public func sign(_ data: Data) throws -> Data { try signingKey().signature(for: data) }
}

public enum Digest {
  /// What the server keeps in place of a write pass, as it works it out itself.
  public static func of(_ pass: String) -> String { of(Data(pass.utf8)) }
  /// How a saved note is named when the server is told to erase it.
  public static func of(_ note: Data) -> String { data(note).urlSafe }
  public static func data(_ bytes: Data) -> Data { Data(SHA256.hash(data: bytes)) }
}

/// Random bytes, for box numbers, passes and note ids.
public func randomBytes(_ count: Int) -> Data {
  SymmetricKey(size: SymmetricKeySize(bitCount: count * 8)).withUnsafeBytes { Data($0) }
}

extension Data {
  /// Base64 that can sit in a link.
  public var urlSafe: String {
    base64EncodedString().replacing("+", with: "-").replacing("/", with: "_").replacing(
      "=", with: "")
  }

  public init?(urlSafe: String) {
    var text = urlSafe.replacing("-", with: "+").replacing("_", with: "/")
    text += String(repeating: "=", count: (4 - text.count % 4) % 4)
    self.init(base64Encoded: text)
  }
}
