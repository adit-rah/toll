import Foundation

/// Where notes between friends go, and where invitation links lead.
struct PostPlace: Sendable {
  let office: URL
  let links: URL

  /// The app's own. Nil until there is one, and then friends say that they can't be reached yet. A
  /// store build is refused while it's nil (check-unfinished.sh).
  static let now: PostPlace? = nil
}
