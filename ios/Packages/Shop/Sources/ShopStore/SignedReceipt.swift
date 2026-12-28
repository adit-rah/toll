#if canImport(StoreKit)
  import CryptoKit
  import Foundation
  import Security

  /// A purchase's receipt as Apple signed it, read on this iPhone. StoreKit checks only the receipts
  /// it hands out itself, and a gift's was handed to someone else.
  struct SignedReceipt {
    struct Payload: Decodable {
      let transactionId: String
      let bundleId: String
      let productId: String
      let revocationDate: Int?
      let environment: String?
      /// Milliseconds since 1970.
      let signedDate: Int?
    }

    let payload: Payload
    private let chain: [Data]
    private let signed: Data
    private let signature: Data

    /// Apple Root CA - G3, by its SHA-256.
    private static let root =
      "63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179"
    /// The mark Apple puts on the certificate that signs purchases: 1.2.840.113635.100.6.11.1.
    private static let storeMark = Data([
      0x06, 0x0A, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x63, 0x64, 0x06, 0x0B, 0x01,
    ])

    init?(_ receipt: Data) {
      let parts = String(decoding: receipt, as: UTF8.self).split(separator: ".")
        .map(String.init)
      struct Header: Decodable {
        let alg: String
        let x5c: [String]
      }
      guard parts.count == 3,
        let head = Self.decode(parts[0]),
        let header = try? JSONDecoder().decode(Header.self, from: head), header.alg == "ES256",
        let body = Self.decode(parts[1]),
        let payload = try? JSONDecoder().decode(Payload.self, from: body),
        let signature = Self.decode(parts[2])
      else { return nil }
      self.payload = payload
      chain = header.x5c.compactMap { Data(base64Encoded: $0) }
      signed = Data("\(parts[0]).\(parts[1])".utf8)
      self.signature = signature
    }

    private static func decode(_ text: String) -> Data? {
      var base = text.replacingOccurrences(of: "-", with: "+")
        .replacingOccurrences(of: "_", with: "/")
      base += String(repeating: "=", count: (4 - base.count % 4) % 4)
      return Data(base64Encoded: base)
    }

    var isFromApple: Bool {
      #if DEBUG
        // Xcode's local test store signs with a certificate of its own.
        if payload.environment == "Xcode" { return isSignedByItsLeaf }
      #endif
      guard let leaf = chain.first, leaf.range(of: Self.storeMark) != nil,
        let last = chain.last,
        SHA256.hash(data: last).map({ String(format: "%02x", $0) }).joined() == Self.root
      else { return false }
      let certificates = chain.compactMap { SecCertificateCreateWithData(nil, $0 as CFData) }
      guard certificates.count == chain.count, let anchor = certificates.last else { return false }
      var trust: SecTrust?
      SecTrustCreateWithCertificates(
        certificates as CFArray, SecPolicyCreateBasicX509(), &trust)
      guard let trust else { return false }
      SecTrustSetAnchorCertificates(trust, [anchor] as CFArray)
      // As of when Apple signed, so an old gift still counts once a certificate has run out.
      if let signedAt = payload.signedDate {
        SecTrustSetVerifyDate(
          trust, Date(timeIntervalSince1970: Double(signedAt) / 1000) as CFDate)
      }
      // Nothing is asked of any server.
      SecTrustSetNetworkFetchAllowed(trust, false)
      return SecTrustEvaluateWithError(trust, nil) && isSignedByItsLeaf
    }

    private var isSignedByItsLeaf: Bool {
      guard let leaf = chain.first,
        let certificate = SecCertificateCreateWithData(nil, leaf as CFData),
        let key = SecCertificateCopyKey(certificate),
        let bytes = SecKeyCopyExternalRepresentation(key, nil) as Data?,
        let public256 = try? P256.Signing.PublicKey(x963Representation: bytes),
        let signature = try? P256.Signing.ECDSASignature(rawRepresentation: signature)
      else { return false }
      return public256.isValidSignature(signature, for: signed)
    }
  }
#endif
