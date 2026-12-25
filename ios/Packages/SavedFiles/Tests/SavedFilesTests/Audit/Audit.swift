import Foundation

@testable import SavedFiles

/// Holds the code, the table of writers and the list against each other.
struct Audit {
  var sources: [Scan.Source]
  var list = Saved.all
  var writers = Writer.all
  var waiting = Writer.waiting

  func faults() -> [String] {
    unknownWriters() + goneWriters() + unknownWrites() + neverWritten() + unknownNames()
  }

  /// The code writes, and nobody said what.
  private func unknownWriters() -> [String] {
    sources.filter { $0.calls > 0 }.compactMap { source in
      guard let writer = writers.first(where: { $0.path == source.path }) else {
        return "\(source.path) writes something that isn't on the list"
      }
      return writer.calls == source.calls
        ? nil : "\(source.path) makes \(source.calls) writes, and the table says \(writer.calls)"
    }
  }

  /// The part is here and the file that wrote isn't, or it writes nothing now. The earlier app's go
  /// when it does.
  private func goneWriters() -> [String] {
    writers.compactMap { writer in
      let source = sources.first { $0.path == writer.path }
      if let source { return source.calls == 0 ? "\(writer.path) writes nothing any more" : nil }
      return isHere(partOf: writer.path) ? "\(writer.path) is gone" : nil
    }
  }

  private func unknownWrites() -> [String] {
    let ids = Set(list.map(\.id))
    let named = writers.map { ($0.path, $0.writes) } + waiting.map { ("a wait", $0.writes) }
    return named.flatMap { path, writes in
      writes.subtracting(ids).sorted().map { "\($0), from \(path), isn't on the list" }
    }
  }

  /// It's on the list, and no code that's here writes it.
  private func neverWritten() -> [String] {
    let here = writers.filter { writer in sources.contains { $0.path == writer.path } }
    return list.compactMap { saved -> String? in
      if saved.age == .leftOver || Writer.elsewhere.contains(saved.id) { return nil }
      let its = here.filter { $0.writes.contains(saved.id) }
      if its.isEmpty {
        if saved.age == .earlier, !hasEarlierApp { return nil }
        return isWaited(for: saved) ? nil : "nothing writes \(saved.id)"
      }
      return its.contains { types(saved, near: $0.path) }
        ? nil : "\(saved.id) isn't named anywhere near what writes it"
    }
  }

  /// A name of a file that nobody listed, whoever writes it.
  private func unknownNames() -> [String] {
    sources.flatMap { source in
      source.fileNames.filter { name in
        let last = name.split(separator: "/").last.map(String.init) ?? name
        return !name.hasPrefix(".") && !Writer.shipped.contains(last)
          && !list.contains { saved in
            saved.place.isFile
              && (saved.covers(fileNamed: name) || saved.name.text?.hasSuffix("/\(last)") == true)
          }
      }.map { "\(source.path) names \($0), which isn't on the list" }
    }
  }

  private var hasEarlierApp: Bool { sources.contains { $0.path.hasPrefix("Packages/TollCore/") } }

  private func isWaited(for saved: Saved) -> Bool {
    waiting.contains { wait in
      guard wait.writes.contains(saved.id) else { return false }
      switch wait.until {
      case .folder(let folder): return !sources.contains { $0.path.hasPrefix(folder + "/") }
      case .words(let words): return !sources.contains { $0.code.contains(words) }
      }
    }
  }

  private func isHere(partOf path: String) -> Bool {
    let parts = path.split(separator: "/")
    // The two test files in the extensions come and go with their package.
    if parts[0] != "Packages" { return false }
    return sources.contains { $0.path.hasPrefix("Packages/\(parts[1])/") }
  }

  private func types(_ saved: Saved, near path: String) -> Bool {
    guard let name = saved.name.text else { return true }
    let parts = path.split(separator: "/")
    let part = parts[0] == "Packages" ? "Packages/\(parts[1])/" : "\(parts[0])/"
    // "block.3" is typed "block.\(index)".
    let last = name.split(separator: "/").last.map(String.init) ?? name
    let typed = "\"" + last.prefix { !$0.isNumber }
    return sources.contains { source in
      source.path.hasPrefix(part)
        && (source.code.contains(typed) || source.code.contains("case " + last)
          || source.path == path && source.code.contains("SavedStore"))
    }
  }
}
