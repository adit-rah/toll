@testable import SavedFiles

extension Writer {
  /// `DiaryDisk` only passes on what the parts write.
  static let diaryWriters: [Writer] = [
    Writer("Packages/Diary/Sources/Diary/DiaryFile.swift", 2, ["caches/what-happened.txt"])
  ]
}
