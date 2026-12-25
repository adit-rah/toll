import Foundation
import Sealing

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public struct Answer: Sendable {
  public let status: Int
  public let body: Data
  public init(status: Int, body: Data) {
    self.status = status
    self.body = body
  }
}

/// One request to the server. Throws when nothing came back.
public protocol Wire: Sendable {
  func post(_ path: String, body: Data, signature: String?) async throws -> Answer
}

/// The one place in the app that opens a connection.
public struct URLSessionWire: Wire {
  private let base: URL
  private let session: URLSession

  /// `patience` is how long a request may go unanswered before it counts as not getting through.
  public init(base: URL, patience: TimeInterval = Numbers.requestTimeout) {
    self.base = base
    // No cookies, no cache, and the same headers from every phone: the usual ones say which version
    // of iOS this is and which language it speaks.
    let settings = URLSessionConfiguration.ephemeral
    settings.httpCookieStorage = nil
    settings.urlCache = nil
    settings.timeoutIntervalForRequest = patience
    settings.httpAdditionalHeaders = [
      "User-Agent": "post", "Accept-Language": "en", "Accept": "*/*",
    ]
    session = URLSession(configuration: settings)
  }

  public func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
    var request = URLRequest(url: base.appending(path: path))
    request.httpMethod = "POST"
    request.httpBody = body
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue(signature, forHTTPHeaderField: "signature")
    let (data, response) = try await session.data(for: request)
    return Answer(status: (response as? HTTPURLResponse)?.statusCode ?? 0, body: data)
  }
}
