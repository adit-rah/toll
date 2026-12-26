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
      + unknownTyped()
  }

  /// The code could write, and nobody said what, or that it only looks.
  private func unknownWriters() -> [String] {
    sources.filter(\.namesKeeper).compactMap { source in
      if Writer.readers.contains(source.path) {
        return source.calls == 0 ? nil : "\(source.path) only looked, and writes now"
      }
      guard let writer = writers.first(where: { $0.path == source.path }) else {
        return "\(source.path) could write something, and isn't in the table"
      }
      return writer.calls == source.calls
        ? nil : "\(source.path) makes \(source.calls) writes, and the table says \(writer.calls)"
    }
  }

  /// The part is here and the file that wrote isn't, or it writes nothing now. The earlier app's can go
  /// at any time.
  private func goneWriters() -> [String] {
    writers.compactMap { writer in
      let source = sources.first { $0.path == writer.path }
      if let source { return source.calls == 0 ? "\(writer.path) writes nothing any more" : nil }
      let isNow = list.contains { $0.age == .now && writer.writes.contains($0.id) }
      return isNow && isHere(partOf: writer.path) ? "\(writer.path) is gone" : nil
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
      if Writer.elsewhere.contains(saved.id) { return nil }
      let its = here.filter { $0.writes.contains(saved.id) }
      if its.isEmpty {
        return saved.age != .now || isWaited(for: saved) ? nil : "nothing writes \(saved.id)"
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
        // Half a name, in a file the table says everything about.
        if name.hasPrefix("."), writers.contains(where: { $0.path == source.path }) { return false }
        return !Writer.shipped.contains(last)
          && !list.contains { saved in
            saved.place.isFile
              && (saved.covers(fileNamed: name) || saved.name.text?.hasSuffix("/\(last)") == true)
          }
      }.map { "\(source.path) names \($0), which isn't on the list" }
    }
  }

  /// A name in the call that writes, of something nobody listed, in a file that's known. A sentence is
  /// no name.
  private func unknownTyped() -> [String] {
    sources.filter { source in writers.contains { $0.path == source.path } }.flatMap { source in
      source.typed.subtracting(Writer.otherWords).filter { name in
        name.wholeMatch(of: /[\w.\-]+/) != nil
          && !list.contains { saved in
            saved.name.covers(name) || saved.file.id == name
              || saved.name.text?.hasSuffix("/\(name)") == true
          }
      }.sorted().map { "\(source.path) writes \"\($0)\", which isn't on the list" }
    }
  }

  private func isWaited(for saved: Saved) -> Bool {
    waiting.contains { wait in
      guard wait.writes.contains(saved.id) else { return false }
      switch wait.until {
      case .folder(let folder): return !sources.contains { $0.path.hasPrefix(folder + "/") }
      case .words(let words): return !sources.contains { $0.code.contains(words) }
      case .name(let name):
        return !sources.contains {
          !$0.path.hasPrefix("Packages/SavedFiles/") && $0.code.contains("\"" + name)
        }
      }
    }
  }

  private func isHere(partOf path: String) -> Bool {
    let parts = path.split(separator: "/")
    // The two test files in the extensions come and go with their package.
    if parts[0] != "Packages" { return false }
    return sources.contains { $0.path.hasPrefix(parts.prefix(4).joined(separator: "/") + "/") }
  }

  private func types(_ saved: Saved, near path: String) -> Bool {
    guard let name = saved.name.text else { return true }
    let parts = path.split(separator: "/")
    let part = parts[0] == "Packages" ? "Packages/\(parts[1])/" : "\(parts[0])/"
    // "block.3" is typed "block.\(index)".
    let last = name.split(separator: "/").last.map(String.init) ?? name
    let typed = "\"" + last.prefix { !$0.isNumber }
    let start = last.hasSuffix(".") ? String(last.dropLast()) : last
    return sources.contains { source in
      source.path.hasPrefix(part)
        && (source.code.contains(typed) || source.code.contains("case " + last)
          || source.code.contains("\"\(start)\"")
          || source.path == path && [".open(", "SavedStore"].contains(where: source.code.contains))
    }
  }
}
