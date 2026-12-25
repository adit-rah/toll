import Foundation

/// The app's name. This is the only place in the code that spells it; a sentence takes it as a gap to
/// fill. The name under the icon and in Apple's questions is `APP_NAME` in `Config/Base.xcconfig`, and a
/// test keeps the two the same.
public struct AppName: Sendable, Hashable, CustomStringConvertible {
  public let text: String

  public init(_ text: String) { self.text = text }

  public static let current = AppName("Dusk")
  /// A longer made-up name, so tests find the sentences that spell the real one or no longer fit.
  public static let placeholder = AppName("Placeholder Name")

  public var description: String { text }
}
