import Foundation
import Testing

@testable import Lock
@testable import TollCore

#if canImport(Darwin)
  /// Read fresh: Foundation caches resource values, which would hide what a write did.
  private func inBackup(_ url: URL) throws -> Bool {
    var fresh = url
    fresh.removeAllCachedResourceValues()
    return try fresh.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup
      != true
  }

  /// D131: the night log holds Health's sleep, so it stays out of the phone's backups from its
  /// first line, and a file from a build before the mark gets it the next time Dusk opens. Darwin
  /// only: Linux has no backup mark, so CI's Mac runs these.
  extension NightKeeperTests {
    /// The log as a build before D131 left it: the same night, in a file that was never marked.
    func unmarkedLog() throws -> Files {
      let made = Files()
      made.log(monday)
      made.keeper.keepRecent(state, model: stamp, now: date(2026, 11, 17, 7, 1), calendar: london)
      let files = Files()
      files.log(monday)
      try Data(contentsOf: made.keeper.nights.url).write(to: files.keeper.nights.url)
      #expect(try inBackup(files.keeper.nights.url))
      return files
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
      let files = try unmarkedLog()
      #expect(
        files.keeper.keep(state, model: stamp, now: date(2026, 11, 17, 9), calendar: london) == 0)
      #expect(try !inBackup(files.keeper.nights.url))
    }

    @Test func healthsCorrectionKeepsTheLogOutOfBackups() throws {
      let files = try unmarkedLog()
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

  /// Setup's draft (D133) can hold what Health said, so each save, which replaces the file, marks
  /// it again (D131).
  extension SetupDraftTests {
    @Test func theDraftStaysOutOfBackupsAfterEverySave() throws {
      let file = freshFile()
      let estimate = SleepEstimate(
        nights: 21,
        usual: .init(asleep: ClockTime(hour: 23, minute: 20), wake: ClockTime(hour: 7, minute: 10)),
        weekends: nil)
      file.save(draft(.sleep, estimate: estimate))
      #expect(try !inBackup(file.url))
      file.save(draft(.around, estimate: estimate))
      #expect(try !inBackup(file.url))
    }
  }
#endif
