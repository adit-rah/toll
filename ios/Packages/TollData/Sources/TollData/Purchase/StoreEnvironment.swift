import StoreKit

/// Where this copy of the app came from.
public enum StoreEnvironment {
  /// TestFlight, App Review or Xcode, by the App Store's signed word. No answer counts as the App
  /// Store, so a testing screen never shows to a customer by mistake.
  public static func isTesting() async -> Bool {
    guard case .verified(let app)? = try? await AppTransaction.shared else { return false }
    return app.environment != .production
  }
}
