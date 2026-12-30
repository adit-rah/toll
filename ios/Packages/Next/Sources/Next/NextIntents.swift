import AppIntents
import PhoneTestDevice

/// The buttons iPhone draws for what isn't the app yet.
public struct NextIntents: AppIntentsPackage {
  public static var includedPackages: [any AppIntentsPackage.Type] { [PhoneTestIntents.self] }
}
