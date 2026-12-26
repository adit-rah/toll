import Foundation
import Promises
import SavedFiles
import Testing

@testable import Diary

@Suite struct FileTests {
  struct Holds: Codable, Sendable, Equatable { var word = secret }
  let clock = Clock()

  private func store(
    _ folders: Folders, _ disk: any Disk, _ format: Format<Holds> = Format(new: Holds())
  ) throws -> SavedStore<Holds> {
    try #require(SavedStore(.day, in: folders.kept, format: format, disk: disk))
  }
  private func write(_ text: String, _ folders: Folders) throws {
    try Data(text.utf8).write(to: folders.kept.appendingPathComponent("day.json"))
  }

  @Test func eachFileIsNotedOnceWhenItsRead() throws {
    try inFolders { folders in
      let diary = clock.diary()
      let store = try store(folders, DiaryDisk(PhoneDisk(), diary))
      _ = store.read()
      #expect(diary.said == [])
      #expect(store.write(Holds()) == .saved)
      for _ in 0..<5 { #expect(store.read().value == Holds()) }
      #expect(store.write(Holds(word: "x")) == .saved)
      #expect(diary.said == [])
      let next = clock.diary()
      let again = try self.store(folders, DiaryDisk(PhoneDisk(), next))
      for _ in 0..<5 { _ = again.read() }
      #expect(next.said == ["file day.json read"])
    }
  }

  @Test func anOlderFileIsBroughtOver() throws {
    try inFolders { folders in
      try write(#"{"schema":1,"value":{"word":"\#(secret)"}}"#, folders)
      let diary = clock.diary()
      let disk = DiaryDisk(PhoneDisk(), diary)
      let store = try store(folders, disk, Format(schema: 2, steps: [1: { $0 }], new: Holds()))
      let read = try #require(store.read().value)
      #expect(store.write(read) == .saved)
      #expect(
        diary.said == [
          "file day.json read",
          "file day.json is an older one, or something in it couldn't be read",
          "file day.json has a copy beside it, as it was",
          "file day.json brought from version 1 to 2",
        ])
    }
  }

  @Test(arguments: [#"{"schema":1,"value":{"word":7}}"#, "Quillon, and no file at all"])
  func aBrokenOneShowsInTheReport(_ text: String) throws {
    try inFolders { folders in
      try write(text, folders)
      let disk = DiaryDisk(PhoneDisk(), clock.diary())
      _ = try store(folders, disk).read()
      let line = FileLook.lines(disk.looks(in: folders)).first { $0.hasPrefix("- day.json") }
      #expect(line?.hasSuffix("older, or not all of it readable") == true)
    }
  }

  @Test func afullDiskAndALockedPhoneAreSaidOnce() throws {
    try inFolders { folders in
      let diary = clock.diary()
      let full = try store(folders, DiaryDisk(BadDisk(isFull: true), diary))
      for _ in 0..<3 { #expect(full.write(Holds()) == .failed) }
      #expect(diary.said == ["file day.json couldn't be written, NSPOSIXErrorDomain 28"])
      try write(#"{"schema":1,"value":{"word":"a"}}"#, folders)
      let sealed = clock.diary()
      let disk = DiaryDisk(BadDisk(isSealed: true), sealed)
      for _ in 0..<3 { _ = try store(folders, disk).read() }
      #expect(sealed.said == ["file day.json couldn't be opened now"])
      #expect(FileLook.lines(disk.looks(in: folders)).contains("- day.json: can't be opened now"))
    }
  }

  /// The lock's files, the diary's own and whatever isn't on the list have no lines.
  @Test func onlyFilesOnTheListAreNamed() throws {
    try inFolders { folders in
      let diary = clock.diary()
      let disk = DiaryDisk(PhoneDisk(), diary)
      for name in ["lock.json", "what-happened.txt", "\(secret).json"] {
        let url = folders.kept.appendingPathComponent(name)
        try disk.put(Data("{}".utf8), at: url, opens: .always, inBackup: false)
        _ = disk.look(at: url)
      }
      #expect(diary.said == [])
    }
  }

  @Test func theNextRunGoesOnFromTheLast() throws {
    try inFolders { folders in
      let diary = clock.diary()
      diary.note(.started)
      clock.pass(5)
      diary.save(in: folders, PhoneDisk())
      let next = clock.diary()
      next.note(.cameToFront)
      next.readEarlier(in: folders, PhoneDisk())
      next.readEarlier(in: folders, PhoneDisk())
      #expect(next.said == ["app started", "came to the front"])
      #expect(next.lines().kept.first?.at == clock.now - 5)
    }
  }

  /// Saved before it was ever read, it doesn't write over what was there.
  @Test func savingReadsFirst() throws {
    try inFolders { folders in
      let diary = clock.diary()
      diary.note(.started)
      diary.save(in: folders, PhoneDisk())
      let next = clock.diary()
      next.note(.left)
      next.save(in: folders, PhoneDisk())
      let last = clock.diary()
      last.readEarlier(in: folders, PhoneDisk())
      #expect(last.said == ["app started", "left the app"])
    }
  }

  @Test func aFileThatCantBeReadOrWrittenIsLetGo() throws {
    try inFolders { folders in
      let url = try #require(folders.folder(for: .caches)).appendingPathComponent(
        "what-happened.txt")
      try Data([0xff, 0x00, 0x0a, 0x37]).write(to: url)
      let diary = clock.diary()
      diary.note(.started)
      diary.save(in: folders, BadDisk(isFull: true))
      #expect(diary.said == ["app started"])
      diary.save(in: folders, PhoneDisk())
      #expect(folders.erase())
      #expect(!FileManager.default.fileExists(atPath: url.path))
      diary.forget()
      diary.readEarlier(in: folders, PhoneDisk())
      #expect(diary.said == [])
    }
  }
}
