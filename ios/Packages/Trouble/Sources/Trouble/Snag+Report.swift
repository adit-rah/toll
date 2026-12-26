import Foundation
import Promises

extension Snag {
  /// Everything "Share what happened" may say. Whatever isn't on the list, or doesn't look the way a
  /// name or a number of iPhone's own looks, is left out here, wherever it came from.
  public static func report(
    _ faults: [Fault], files: [File], frames: [String], known: Set<SavedFile.ID>, app: String,
    iOS: String, phone: String
  ) -> Snag? {
    guard !faults.isEmpty else { return nil }
    let events = faults.sorted { $0.last < $1.last }.map { fault in
      Event(
        fault.what, times: fault.times, last: fault.last,
        file: fault.file.flatMap { known.contains($0) ? $0 : nil },
        error: fault.error.flatMap(number))
    }
    return Snag(
      app: version(app), iOS: version(iOS), phone: kind(phone), events: events,
      files: files.filter { known.contains($0.name) }.sorted { $0.name < $1.name }
        .map { File(name: $0.name, bytes: rounded($0.bytes)) },
      frames: frames.filter(isFrame).prefix(CrashFrames.most).map { $0 })
  }

  /// "NSCocoaErrorDomain 640". Apple's own names only: another could say anything.
  static func number(_ said: String) -> String? {
    said.wholeMatch(of: /(NSCocoaErrorDomain|NSPOSIXErrorDomain|NSOSStatusErrorDomain) -?\d{1,6}/)
      != nil ? said : nil
  }

  /// "Toll + 81240": a piece of the program and a place in it.
  static func isFrame(_ said: String) -> Bool {
    said.wholeMatch(of: /[A-Za-z][A-Za-z0-9_.]{0,39} \+ \d{1,12}/) != nil
  }

  /// To the next thousand: an exact size could tell how much someone has written.
  static func rounded(_ bytes: Int) -> Int { bytes <= 0 ? 0 : (bytes + 999) / 1000 * 1000 }
}
