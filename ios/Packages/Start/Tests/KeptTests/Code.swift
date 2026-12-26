import Foundation
import Testing

/// One file of the app's own code.
struct Code {
  let path: String
  let text: String

  /// The types in it that say themselves how they're read, or which fields are.
  var readThemselves: [String] {
    let lines = text.components(separatedBy: "\n")
    return lines.indices.compactMap { index in
      let line = lines[index]
      // Searching with a pattern is slow, and nearly every line can do without.
      guard line.contains("Decoder)") || line.contains("CodingKey"),
        line.contains(/init\(from \w+: (any )?Decoder\)|enum \w+: String, CodingKey/)
      else {
        return nil
      }
      let depth = Self.indent(line)
      // The type it's in starts on the nearest line above that's further out.
      return lines[..<index].reversed().lazy.filter { Self.indent($0) < depth }
        .compactMap { above in
          above.firstMatch(of: /\b(?:struct|class|enum|extension|actor) ([\w.]+)/)
            .map { String($0.output.1) }
        }.first
    }
  }

  static func indent(_ line: String) -> Int {
    line.allSatisfy(\.isWhitespace) ? .max : line.prefix { $0 == " " }.count
  }

  /// The app before the parts, which goes with the last of them. Its files have tests of their own.
  private static let old = ["TollCore", "TollData", "TollFeatures", "SleepModel"]
  private static let oldLock = ["Lock/Sources/Lock/", "Lock/Sources/LockOnPhone/"]

  static func ofTheApp() throws -> [Code] {
    let packages = (0..<4).reduce(URL(filePath: #filePath)) { url, _ in
      url.deletingLastPathComponent()
    }
    var found: [Code] = []
    for package in try FileManager.default.contentsOfDirectory(atPath: packages.path).sorted()
    where !old.contains(package) {
      let sources = packages.appending(path: "\(package)/Sources")
      let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)
      for case let url as URL in files ?? .init() where url.pathExtension == "swift" {
        let path = String(url.path.dropFirst(packages.path.count + 1))
        guard !oldLock.contains(where: path.hasPrefix) else { continue }
        found.append(Code(path: path, text: try String(contentsOf: url, encoding: .utf8)))
      }
    }
    try #require(found.count > 100)
    return found
  }
}
