import AlarmDevice
import AppIntents
import PhoneTestDevice

/// The buttons iPhone draws for the parts put together here.
public struct NextIntents: AppIntentsPackage {
  public static var includedPackages: [any AppIntentsPackage.Type] {
    [AlarmIntents.self, PhoneTestIntents.self]
  }
}
