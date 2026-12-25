import Foundation
import Promises

// The tests that aren't about waiting for iCloud have its keys already.
private func waited() async throws(PostError) -> ICloudWait {
  do { return try await ICloudWait(arrived: { true }) } catch { throw .offline }
}

extension PostPart {
  func openBox(deliverTo token: Data?) async throws(PostError) -> BoxAddress {
    try await openBox(deliverTo: token, after: waited())
  }
}
