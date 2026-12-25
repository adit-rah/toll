import Foundation
import Promises
import Testing

@testable import SavedFiles

/// "Delete everything" is one door, and nothing the app saves goes around it.
struct OneDoorTests {
  private static let found = Result { try Scan.everything(in: Scan.ios) }
  private static let types = Result { try OneDoor.straight(in: found.get()) }

  /// What a new file with this line in it would be told.
  private func told(_ line: String) throws -> [String] {
    let new = try Scan.source("Packages/New/Sources/New/A.swift", line + "\n")
    return try OneDoor.around([new], Self.types.get())
  }

  @Test func everythingGoesThroughIt() throws {
    let faults = try OneDoor(sources: Self.found.get()).faults()
    #expect(faults.isEmpty, "\(faults.joined(separator: "\n"))")
  }

  @Test(arguments: [
    "let s = SavedStore<Int>(.plan, in: folder)", "let s = SavedStore(.plan, in: folder, disk: d)",
    "let c = PartContext(kept: folder, disk: PhoneDisk())", "try data.write(to: url)",
    "try FileManager.default.moveItem(at: a, to: b)", "AnswersFile<Int>(.setup, kept: folder)",
    "let k = NightChoices(kept: folder)", "UserDefaults.standard.set(true, forKey: \"new\")",
    "NightsFile(kept: folder)?.fill(from: [], earlier: { nil }, at: now, in: calendar)",
  ])
  func aNewFileThatGoesAroundItFails(_ line: String) throws {
    #expect(try told(line).count == 1)
  }

  @Test(arguments: [
    "let f = AnswersFile<Int>(.setup, kept: folder, files: files)",
    "let s = files.open(.plan, in: folder, format: Format<Int>())",
    "init(kept: URL, disk: any Disk = PhoneDisk()) {}",
    "func read() -> SavedStore<Int>.Reading { .nothing }",
  ])
  func oneThatGoesThroughItIsFine(_ line: String) throws {
    #expect(try told(line).isEmpty)
  }

  /// A new file waits to be saved without anyone asking for it.
  @Test func whatIsntSavedWaitsUnlessItsRowSaysWhyNot() throws {
    let new = Saved(SavedFile("diary.json", holds: "", writer: .app, kept: .untilDeleted), .kept)
    #expect(new.waiting?.file.id == "waiting-diary.json")

    let files = Saved.all.filter {
      $0.place.isFile && $0.age == .now && $0.file.writer != .lock && !Saved.phoneTest.contains($0)
    }
    for saved in files {
      switch saved.ifUnsaved {
      case .waits:
        let row = try #require(saved.waiting, "\(saved.id)")
        #expect(Saved.all.contains(row), "\(saved.id) waits in a file that isn't on the list")
        #expect(row.place == saved.place && row.opens == saved.opens && !row.isInBackup)
        #expect(row.file.aboutHealth == saved.file.aboutHealth)
      case .isLeft(let why): #expect(!why.isEmpty && saved.waiting == nil, "\(saved.id)")
      }
    }
    #expect(files.filter { $0.waiting != nil }.count > 10)
  }
}
