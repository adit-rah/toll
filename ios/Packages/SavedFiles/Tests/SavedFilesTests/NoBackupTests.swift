import Foundation
import Promises
import Testing

@testable import SavedFiles

/// No answer about health in a backup, iCloud's or a computer's: by the list, and by the marks the files
/// really get.
struct NoBackupTests {
  private static let shared = URL(filePath: "/shared")
  private static let folders = Folders(shared: shared, own: URL(filePath: "/own"))

  /// Why anything about health on this list could be in a backup. Empty when nothing can.
  private func faults(_ list: [Saved]) -> [String] {
    list.filter(\.file.aboutHealth).flatMap { saved -> [String] in
      guard saved.place.isFile, let folder = Self.folders.folder(for: saved.place),
        case .exact(let name) = saved.name
      else { return ["\(saved.id) isn't a file on this phone"] }
      let path = folder.appendingPathComponent(name).path
      let disk = PretendDisk()
      var faults: [String] = []
      if saved.age == .now {
        // Whoever writes it, the folder it's in is marked.
        if saved.place != .kept { faults.append("\(saved.id) isn't in the kept folder") }
        if saved.opens == .always {
          faults.append("\(saved.id) opens before the phone is unlocked")
        }
        // And the file is marked as well, so it stays out if the folder's mark is lost.
        let store = SavedStore<[String]>(saved, in: folder, disk: disk)
        if store?.write(["yes"]) != .saved || disk.files[path]?.inBackup != false {
          faults.append("\(saved.id) isn't marked")
        }
      }
      // As a writer that marks nothing leaves it, or the earlier app did.
      disk.put("yes", at: path)
      if !Self.folders.prepare(disk: disk) || !disk.inBackup.isEmpty {
        faults.append("\(saved.id) is in a backup")
      }
      return faults
    }
  }

  @Test func noAnswerAboutHealthCanBeInABackup() {
    #expect(faults(Saved.all).isEmpty)
    let names = Set(Saved.all.filter(\.file.aboutHealth).map(\.id))
    #expect(names.isSuperset(of: ["kept/plan.json", "kept/health.json", "kept/setup.json"]))
  }

  /// The check itself: each of these could be in a backup.
  @Test(arguments: [Saved.Place.shared, .own, .choices, .keychain, .iCloudKeychain, .server])
  func aFileAnywhereElseFails(place: Saved.Place) {
    let file = SavedFile(
      "answers.json", holds: "x", writer: .app, kept: .untilDeleted, aboutHealth: true)
    #expect(!faults([Saved(file, place)]).isEmpty)
    #expect(faults([Saved(file, .kept)]).isEmpty)
    #expect(!faults([Saved(file, .kept, opens: .always)]).isEmpty)
  }

  /// Asking for it to be in a backup doesn't help either.
  @Test func aboutHealthWinsOverInBackup() {
    let file = SavedFile(
      "answers.json", holds: "x", writer: .app, kept: .untilDeleted, inBackup: true,
      aboutHealth: true)
    #expect(!Saved(file, .kept).isInBackup)
  }
}
