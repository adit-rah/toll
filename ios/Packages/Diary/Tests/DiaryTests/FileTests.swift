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
      var names = Names()
      let line = FileLook.lines(disk.looks(in: folders), &names).first {
        $0.hasPrefix("- day.json")
      }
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
      var names = Names()
      let lines = FileLook.lines(disk.looks(in: folders), &names)
      #expect(lines.contains("- day.json: can't be opened now"))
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

  /// What nobody listed isn't in the diary's own file either, and the next run doesn't take over what a
  /// file from before said by name.
  @Test func theFileHidesWhatNobodyListed() throws {
    try inFolders { folders in
      let file = folders.kept.appendingPathComponent("what-happened.txt")
      try Data("\n1772580000000 1 page \(secret);".utf8).write(to: file)
      let diary = opened(clock, in: folders.kept)
      diary.note(.stage(.page(PageID(secret))))
      diary.note(.stage(.input(.tap(secret), on: .tonight)))
      diary.waitForFile()
      #expect(try String(contentsOf: file, encoding: .utf8).contains("tap hidden-2 on tonight;"))
      let next = opened(clock, in: folders.kept)
      #expect(
        next.said == ["app started", "page hidden-1", "tap hidden-2 on tonight", "app started"])
      let written = try String(contentsOf: file, encoding: .utf8).split(separator: "\n").dropFirst()
      #expect(!written.isEmpty && !written.contains { $0.contains(secret) })
    }
  }
}
