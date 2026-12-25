#if os(iOS)
  import Foundation
  import PhoneTest

  /// The one file of entries, in the App Group when the build has one so the extensions can add to
  /// it. Only ever appended to.
  public enum Journal {
    public static var group: String {
      Bundle.main.object(forInfoDictionaryKey: "TollAppGroup") as? String ?? "group.com.advan.toll"
    }

    /// In the App Group when it can be written, so the extensions add to the same file; otherwise
    /// the app's own folder, so the pages still work when the group is broken.
    public static let folder: URL = {
      let shared = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
      for base in [shared, URL.applicationSupportDirectory].compactMap({ $0 }) {
        let folder = base.appending(path: "phone-test", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if FileManager.default.isWritableFile(atPath: folder.path) { return folder }
      }
      return URL.temporaryDirectory
    }()

    /// Writes, reads and removes a file in the App Group. False when iPhone gives no container for
    /// it, and otherwise throws what iPhone said.
    public static func probeGroup() throws -> Bool {
      guard
        let shared = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
      else { return false }
      let probe = shared.appending(path: "phone-test-probe")
      try Data("ok".utf8).write(to: probe)
      _ = try Data(contentsOf: probe)
      try FileManager.default.removeItem(at: probe)
      return true
    }

    static var file: URL { folder.appending(path: "entries.txt") }

    public static func add(_ kind: String, _ fields: [String: String] = [:]) {
      let line = Entry(at: Date(), kind: kind, fields: fields).line + "\n"
      // "Delete everything" takes the folder with it.
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      // O_APPEND: the app and an extension may write at the same moment.
      let handle = open(file.path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
      guard handle >= 0 else { return }
      defer { close(handle) }
      _ = line.withCString { write(handle, $0, strlen($0)) }
    }

    /// The file is never locked: an extension only appends, so reading can't wait for one.
    public static func entries() -> [Entry] {
      Entry.all(in: String(decoding: tail(file), as: UTF8.self))
    }

    /// No more than the newest 2 MB, so a file gone wrong can't fill the memory. Damaged lines are
    /// skipped.
    private static func tail(_ url: URL) -> Data {
      let limit: UInt64 = 2_000_000
      guard let handle = try? FileHandle(forReadingFrom: url) else { return Data() }
      defer { try? handle.close() }
      let size = (try? handle.seekToEnd()) ?? 0
      try? handle.seek(toOffset: size > limit ? size - limit : 0)
      return (try? handle.read(upToCount: Int(limit))) ?? Data()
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
      return try? JSONDecoder().decode(type, from: tail(url))
    }
  }
#endif
