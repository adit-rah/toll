import Alarm
import Foundation
import Keeping
import Promises
import StartKeepers
import Testing

@testable import SavedFiles
@testable import SetupPages
@testable import StartDevice

/// What the pages were told, by whoever keeps it for as long as the app runs, while everything is
/// deleted.
@MainActor struct GatesTests {
  private func inFolders(_ use: (Folders, Gates) async throws -> Void) async throws {
    let shared = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: shared) }
    let folders = Folders(shared: shared)
    #expect(folders.prepare())
    try await use(folders, Gates { false })
  }

  private nonisolated static func done() -> EraseResult { EraseResult(left: [], isNoteSafe: true) }

  private func names(in folders: Folders) -> [String]? {
    try? FileManager.default.contentsOfDirectory(atPath: folders.kept.path)
  }

  /// Someone's last tap comes while the files are going.
  @Test func whatIsSaidWhileEverythingGoesIsntKept() async throws {
    try await inFolders { folders, gates in
      let choices = NightChoices(kept: folders.kept, files: gates.files)
      choices.keep(topic: .trains)
      #expect(names(in: folders) == ["night.json"])

      gates.shut()
      let result = await gates.deleting {
        #expect(folders.erase())
        await choices.keep(topic: .gardens)
        return Self.done()
      }
      #expect(result == Self.done())
      #expect(names(in: folders) == [])

      choices.keep(topic: .gardens)
      #expect(names(in: folders) == ["night.json"])
    }
  }

  /// What couldn't all be erased would be erased at the next try, with whatever was written since.
  @Test func itStaysShutUntilSetupMayBegin() async throws {
    try await inFolders { folders, gates in
      gates.shut()
      _ = await gates.deleting { EraseResult(left: [.files], isNoteSafe: false) }
      #expect(!gates.now.isOpen)
      _ = await gates.deleting { Self.done() }
      #expect(gates.now.isOpen)
    }
  }

  /// Whoever wants out asks this, and the file that would say may be the one that's stuck.
  @Test func whetherADeletionIsAtWorkIsAnsweredWithoutAFile() async throws {
    let gates = Gates {
      Issue.record("it looked in the file")
      return true
    }
    #expect(!gates.isKnownShut)
    gates.shut()
    #expect(gates.isKnownShut)
    _ = await gates.deleting { Self.done() }
    #expect(!gates.isKnownShut)
  }

  /// Nothing was deleted, so the parts go on with the gate they have.
  @Test func anOpeningWithNothingToDeleteLeavesItAsItIs() async throws {
    let gates = Gates { false }
    let before = gates.now
    _ = await gates.deleting { nil }
    #expect(gates.now === before)
  }

  /// One look for something to finish was still going when everything was deleted.
  @Test func anOlderLookDoesntOpenIt() async throws {
    let gates = Gates { false }
    _ = await gates.deleting {
      gates.shut()
      return nil
    }
    #expect(!gates.now.isOpen)
  }
}
