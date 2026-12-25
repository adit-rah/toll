import Foundation
import Synchronization
import Testing

@testable import SavedFiles

struct UpkeepTests {
  private static let kept = URL(filePath: "/shared/kept")
  private static let path = "/shared/kept/upkeep.json"
  private static let now = Date(timeIntervalSince1970: 1_798_200_000)
  private static func day(_ days: Double) -> Date { now.addingTimeInterval(days * 86400) }

  /// Counts its pieces, and can do something at one of them.
  private final class Counting: Job {
    let name: String
    let pieces: Int
    let at: @Sendable (Int) -> Void
    private let count = Mutex(0)
    var did: Int { count.withLock { $0 } }

    init(_ name: String, pieces: Int = 3, at: @escaping @Sendable (Int) -> Void = { _ in }) {
      (self.name, self.pieces, self.at) = (name, pieces, at)
    }
    func next(at time: JobTime) -> Went {
      let piece = count.withLock {
        $0 += 1
        return $0
      }
      at(piece)
      return piece % pieces == 0 ? .done : .more
    }
  }
  private static func upkeep(
    _ jobs: [any Job], _ disk: PretendDisk, build: String = "1"
  ) throws -> Upkeep {
    try #require(Upkeep(jobs, kept: kept, disk: disk, build: build))
  }

  @Test func eachJobIsDoneToItsEndOnceADay() async throws {
    let disk = PretendDisk()
    let jobs = [Counting("one"), Counting("two", pieces: 5)]
    for hours in [0, 1, 12, 19] {
      await try Self.upkeep(jobs, disk).run(at: Self.day(Double(hours) / 24))
    }
    #expect(jobs.map(\.did) == [3, 5])
    await try Self.upkeep(jobs, disk).run(at: Self.day(1))
    #expect(jobs.map(\.did) == [6, 10])
    // A new version starts at once.
    await try Self.upkeep(jobs, disk, build: "2").run(at: Self.day(1))
    #expect(jobs.map(\.did) == [9, 15])
  }

  /// The app was gone in the middle of a job, whatever stopped it. The others go on.
  @Test func aJobThatStoppedTheAppIsntTriedAgainByThisVersion() async throws {
    let disk = PretendDisk()
    let bad = Counting("bad", at: { if $0 == 2 { disk.stop() } })
    let good = Counting("good")
    await try Self.upkeep([bad, good], disk).run(at: Self.now)
    disk.set(.none)
    let did = bad.did
    for days in 0..<3 {
      await try Self.upkeep([bad, good], disk).run(at: Self.day(Double(days)))
    }
    #expect(bad.did == did && good.did >= 9)
    await try Self.upkeep([bad, good], disk, build: "2").run(at: Self.day(3))
    #expect(bad.did > did)
  }

  @Test func stoppingComesBackBetweenTwoPiecesAndNothingFollows() async throws {
    let disk = PretendDisk()
    let begun = AsyncStream.makeStream(of: Void.self)
    let long = Counting("long", pieces: .max, at: { if $0 == 3 { begun.continuation.yield() } })
    let after = Counting("after")
    let upkeep = try Self.upkeep([long, after], disk)
    let run = Task { await upkeep.run(at: Self.now) }
    for await _ in begun.stream { break }
    await upkeep.stop()
    let (did, files) = (long.did, disk.files)
    await run.value
    await upkeep.run(at: Self.day(2))
    #expect(long.did == did && after.did == 0 && disk.files == files)
    // It was stopped, and didn't stop the app: it goes on next time.
    let next = Counting("long")
    await try Self.upkeep([next], disk).run(at: Self.now)
    #expect(next.did == 3)
  }

  /// The app was left, and iPhone is about to put it to sleep. That's no reason to give a job up.
  @Test func pausedItGoesOnAtTheNextRun() async throws {
    let disk = PretendDisk()
    let begun = AsyncStream.makeStream(of: Void.self)
    let long = Counting("long", pieces: 1000, at: { if $0 == 3 { begun.continuation.yield() } })
    let upkeep = try Self.upkeep([long], disk)
    let run = Task { await upkeep.run(at: Self.now) }
    for await _ in begun.stream { break }
    await upkeep.pause()
    await run.value
    let note = try #require(SavedStore<Upkeep.Note>(.upkeep, in: Self.kept, disk: disk))
    let kept = try #require(note.read().value)
    #expect(kept.trying == nil && kept.gaveUp.isEmpty)
    await upkeep.run(at: Self.now)
    #expect(long.did == 1000)
  }

  /// "Delete everything" stops it first, and an app that's asked again must not put a file back.
  @Test func onceStoppedItWritesNothingAtAll() async throws {
    let disk = PretendDisk()
    let job = Counting("one")
    let upkeep = try Self.upkeep([job], disk)
    await upkeep.stop()
    await upkeep.run(at: Self.now)
    #expect(job.did == 0 && disk.files.isEmpty && disk.steps == 0)
  }

  @Test func askedTwiceAtOnceItRunsOnce() async throws {
    let job = Counting("one")
    let upkeep = try Self.upkeep([job], PretendDisk())
    async let one: Void = upkeep.run(at: Self.now)
    async let two: Void = upkeep.run(at: Self.now)
    _ = await (one, two)
    #expect(job.did == 3)
  }

  /// Nobody would know which job it was if one stopped the app.
  @Test func withoutItsNoteNothingRuns() async throws {
    let job = Counting("one")
    let full = PretendDisk()
    full.set(.full)
    await try Self.upkeep([job], full).run(at: Self.now)
    let locked = PretendDisk()
    await try Self.upkeep([Counting("other")], locked).run(at: Self.now)
    locked.lock(true)
    await try Self.upkeep([job], locked).run(at: Self.day(1))
    #expect(job.did == 0)
  }

  /// It once ran while the clock was years ahead.
  @Test func aClockSetBackHoldsNothingUp() async throws {
    let disk = PretendDisk()
    let job = Counting("one")
    await try Self.upkeep([job], disk).run(at: Self.day(4000))
    await try Self.upkeep([job], disk).run(at: Self.now)
    #expect(job.did == 6)
    let note = try #require(SavedStore<Upkeep.Note>(.upkeep, in: Self.kept, disk: disk))
    #expect(note.read().value?.first == Self.now)
  }
}
