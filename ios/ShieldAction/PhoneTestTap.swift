@preconcurrency import FamilyControls
import Foundation
@preconcurrency import ManagedSettings
import TollCore
import WidgetKit

/// A tap on an app the phone test locked: which kind of ticket iPhone handed over. The files are the
/// ones in ios/Packages/PhoneTest. Goes when the phone test goes.
enum PhoneTestTap {
  private static var store: ManagedSettingsStore { ManagedSettingsStore(named: .init("phonetest")) }
  private static var folder: URL { AppGroup.containerURL.appending(path: "phone-test") }

  private static var chosen: FamilyActivitySelection? {
    guard store.shield.applications != nil || store.shield.applicationCategories != nil else {
      return nil
    }
    return read("selection.json", FamilyActivitySelection.self)
  }

  private struct Pending: Decodable { var due: Date }

  /// A tap after the lock's end lifts it, should the timer not have. So does one with no readable
  /// end.
  private static func lifted() -> Bool {
    guard store.shield.applications != nil || store.shield.applicationCategories != nil else {
      return false
    }
    let left = read("pending.json", Pending.self)?.due.timeIntervalSinceNow ?? 0
    guard left <= 0 || left > 960 else { return false }
    store.clearAllSettings()
    return true
  }

  static func took(_ application: ApplicationToken) -> Bool {
    if lifted() { return true }
    guard let chosen, chosen.applicationTokens.contains(application) else { return false }
    // A letter for each different ticket, in the order they came. The ticket stays on the phone.
    var known = read("tokens.json", [Data].self) ?? []
    guard let data = try? JSONEncoder().encode(application) else { return false }
    if !known.contains(data) {
      known.append(data)
      write(known, "tokens.json")
    }
    let index = known.firstIndex(of: data) ?? 0
    record("app", index < 26 ? String(UnicodeScalar(UInt8(65 + index))) : "\(index)")
    return true
  }

  static func took(_ category: ActivityCategoryToken) -> Bool {
    if lifted() { return true }
    guard let chosen, chosen.categoryTokens.contains(category) else { return false }
    record("group", "-")
    return true
  }

  private static func record(_ handed: String, _ label: String) {
    let parts = Bundle.main.bundleURL.pathComponents
    let app = parts.firstIndex { $0.hasSuffix(".app") } ?? 0
    let install = app > 0 ? String(parts[app - 1].prefix(8)) : "?"
    var time = timeval()
    var size = MemoryLayout<timeval>.stride
    _ = sysctlbyname("kern.boottime", &time, &size, nil, 0)
    // The hour of the last restart is enough to tell two starts apart.
    let line =
      "\(Date().formatted(.iso8601)) app.tap boot=\(time.tv_sec / 3600) build=\(install) "
      + "handed=\(handed) label=\(label)\n"
    let file = open(
      folder.appending(path: "entries.txt").path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
    if file >= 0 {
      _ = line.withCString { Darwin.write(file, $0, strlen($0)) }
      close(file)
    }
    write(Date(), "refresh.json")
    WidgetCenter.shared.reloadAllTimelines()
  }

  private static func read<Value: Decodable>(_ name: String, _ type: Value.Type) -> Value? {
    (try? Data(contentsOf: folder.appending(path: name)))
      .flatMap { try? JSONDecoder().decode(type, from: $0) }
  }

  private static func write<Value: Encodable>(_ value: Value, _ name: String) {
    try? JSONEncoder().encode(value).write(to: folder.appending(path: name), options: .atomic)
  }
}
