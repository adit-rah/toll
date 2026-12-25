import Foundation
import SavedFiles

extension Folders {
  /// The folder the app shares with its extensions, by the name in the app's settings. Nil when
  /// iPhone doesn't give it.
  public static func onPhone(isApp: Bool) -> Folders? {
    #if canImport(Darwin)
      let named = Bundle.main.object(forInfoDictionaryKey: "TollAppGroup") as? String
      let group = named ?? "group.com.advan.toll"
      return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group).map {
        Folders(shared: $0, own: isApp ? URL.homeDirectory : nil)
      }
    #else
      return nil
    #endif
  }
}
