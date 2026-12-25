import Foundation
import Promises

@testable import PostOffice

// The tests that aren't about waiting for iCloud have its keys already.
private func waited() async throws(PostError) -> ICloudWait {
  do { return try await ICloudWait(arrived: { true }) } catch { throw .offline }
}

extension Post {
  func openBox(deliverTo token: Data?) async throws(PostError) -> BoxAddress {
    try await openBox(deliverTo: token, after: waited())
  }
}

extension LettersPart {
  func openBox(deliverTo token: Data?) async throws(PostError) -> BoxAddress {
    try await openBox(deliverTo: token, after: waited())
  }
}
