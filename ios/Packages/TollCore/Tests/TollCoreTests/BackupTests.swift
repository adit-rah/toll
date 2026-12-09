import Foundation
import Testing

@testable import TollCore

#if canImport(Darwin)
  /// D131: the night log holds Health's sleep, so it stays out of the phone's backups from its
  /// first line, and a file from a build before the mark gets it the next time Dusk opens. Darwin
  /// only: Linux has no backup mark, so CI's Mac runs these.
  extension NightKeeperTests {
    /// Read fresh: Foundation caches resource values, which would hide what a write did.
    func inBackup(_ url: URL) throws -> Bool {
      var fresh = url
      fresh.removeAllCachedResourceValues()
      return try fresh.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup
        != true
    }

    func putBack(_ url: URL) throws {
      var values = URLResourceValues()
      values.isExcludedFromBackup = false
      var target = url
      target.removeAllCachedResourceValues()
      try target.setResourceValues(values)
      #expect(try inBackup(url))
    }

    @Test func theMonitorsFirstNightIsKeptOutOfBackups() throws {
      let files = Files()
      files.log(monday)
      #expect(
        files.keeper.keepRecent(
          state, model: stamp, now: date(2026, 11, 17, 7, 1), calendar: london)
          == 1)
      #expect(try !inBackup(files.keeper.nights.url))
    }

    @Test func aLogFromAnEarlierBuildIsMarkedWhenDuskOpens() throws {
      let files = Files()
      files.log(monday)
      files.keeper.keepRecent(state, model: stamp, now: date(2026, 11, 17, 7, 1), calendar: london)
      try putBack(files.keeper.nights.url)
      #expect(try inBackup(files.keeper.nights.url))
      #expect(
        files.keeper.keep(state, model: stamp, now: date(2026, 11, 17, 9), calendar: london) == 0)
      #expect(try !inBackup(files.keeper.nights.url))
    }

    @Test func healthsCorrectionKeepsTheLogOutOfBackups() throws {
      let files = Files()
      files.log(monday)
      files.keeper.keepRecent(state, model: stamp, now: date(2026, 11, 17, 7, 1), calendar: london)
      try putBack(files.keeper.nights.url)
      let slept = SleepNight(
        night: date(2026, 11, 16, 0), onset: date(2026, 11, 16, 23, 5),
        wake: date(2026, 11, 17, 6, 50), asleepMinutes: 440, awakeMinutes: 15, source: .watch)
      #expect(files.keeper.nights.correct(with: [slept], calendar: london) == 1)
      #expect(try !inBackup(files.keeper.nights.url))
    }

    /// The model file is replaced whole on each write, which drops the mark, so its writer marks
    /// it again each time; a file not there yet isn't made.
    @Test func aReplacedFileIsMarkedAgainAndAMissingOneLeftAlone() throws {
      let files = Files()
      let model = files.folder.appending(path: "model.json")
      AppGroup.keepOutOfBackup(model)
      #expect(!FileManager.default.fileExists(atPath: model.path))
      CoordinatedFile.update(model) { _ in Data("{}".utf8) }
      AppGroup.keepOutOfBackup(model)
      #expect(try !inBackup(model))
      CoordinatedFile.update(model) { _ in Data("{\"a\":1}".utf8) }
      AppGroup.keepOutOfBackup(model)
      #expect(try !inBackup(model))
    }
  }
#endif
