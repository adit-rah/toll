import Foundation
import SavedFiles

extension Folders {
  /// The folder the app shares with its extensions, by the name in the app's settings. Nil when
  /// iPhone doesn't give it.
  public static func onPhone(isApp: Bool) -> Folders? {
    #if canImport(Darwin)
      let named = Bundle.main.object(forInfoDictionaryKey: "TollAppGroup") as? String
      let group = named ?? "group.com.advan.toll"
      var shared = FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: group)
      // A simulator build may be given no shared folder. A plain one stands in, on a simulator only.
      #if targetEnvironment(simulator)
        shared = shared ?? URL.applicationSupportDirectory.appending(path: "simulator-group")
      #endif
      return shared.map { Folders(shared: $0, own: isApp ? URL.homeDirectory : nil) }
    #else
      return nil
    #endif
  }
}
