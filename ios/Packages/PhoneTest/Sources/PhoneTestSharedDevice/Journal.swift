#if os(iOS)
  import Foundation
  import PhoneTest

  /// The one file of entries, in the App Group when the build has one so the extensions can add to
  /// it. Only ever appended to.
  public enum Journal {
    public static var folder: URL {
      let group = Bundle.main.object(forInfoDictionaryKey: "PhoneTestAppGroup") as? String
      let base =
        group.flatMap {
          FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0)
        }
        ?? URL.applicationSupportDirectory
      let folder = base.appending(path: "phone-test", directoryHint: .isDirectory)
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      return folder
    }

    static var file: URL { folder.appending(path: "entries.txt") }

    public static func add(_ kind: String, _ fields: [String: String] = [:]) {
      let line = Entry(at: Date(), kind: kind, fields: fields).line + "\n"
      // O_APPEND: the app and an extension may write at the same moment.
      let handle = open(file.path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
      guard handle >= 0 else { return }
      defer { close(handle) }
      _ = line.withCString { write(handle, $0, strlen($0)) }
    }

    public static func entries() -> [Entry] {
      Entry.all(in: (try? String(contentsOf: file, encoding: .utf8)) ?? "")
    }

    /// A copy to share, as a text file.
    public static func report() -> URL? {
      let url = URL.temporaryDirectory.appending(path: "phone-test.txt")
      do {
        try Report.file(entries()).write(to: url, atomically: true, encoding: .utf8)
        return url
      } catch {
        return nil
      }
    }

    /// Small things a test has to remember between wakes. Never shared.
    public static func keep<Value: Codable>(_ value: Value?, as name: String) {
      let url = folder.appending(path: name + ".json")
      guard let value, let data = try? JSONEncoder().encode(value) else {
        try? FileManager.default.removeItem(at: url)
        return
      }
      try? data.write(to: url, options: .atomic)
    }

    public static func kept<Value: Codable>(_ type: Value.Type, as name: String) -> Value? {
      let url = folder.appending(path: name + ".json")
      return (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }
  }
#endif
