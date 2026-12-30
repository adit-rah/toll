import Foundation
import Pages
import Promises
import SavedFiles
import Synchronization
import Testing

@testable import Diary

/// The app is stopped at any moment, and its last steps are in the file.
@Suite @MainActor struct KilledTests {
  let clock = Clock()

  private func inFolder(_ body: (URL) async throws -> Void) async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
      "killed-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    try await body(folder)
  }
  private func file(_ folder: URL) -> URL { folder.appendingPathComponent("what-happened.txt") }
  private func size(_ folder: URL) -> Int { (try? Data(contentsOf: file(folder)))?.count ?? 0 }

  /// What someone does, one step at a time. The one in the middle is a send that's carried out.
  private var steps: [@MainActor (Diary) async -> Void] {
    let lockNow = PageStep.send(.lock(.lockNow(from: .app)))
    return [
      { $0.note(.cameToFront) }, { $0.note(.stage(.page(.tonight))) },
      { $0.note(.stage(.input(.tap("lock-now"), on: .tonight))) },
      { diary in
        _ = await diary.around(lockNow, { snapshot(at: Date.distantPast) }, carry: { nil })
      },
      { $0.note(.stage(.wayOut)) }, { $0.note(.left) },
    ]
  }
  private static let said = [
    "app started", "came to the front", "page tonight", "tap lock-now on tonight",
    "send lock.lockNow: done", "way out", "left the app",
  ]

  @Test func killedBetweenAnyTwoStepsTheOnesBeforeAreThere() async throws {
    for count in 0...steps.count {
      try await inFolder { folder in
        let diary = opened(clock, in: folder)
        for step in steps.prefix(count) { await step(diary) }
        diary.waitForFile()
        // Nothing is said to it: it's just gone.
        let next = opened(clock, in: folder)
        #expect(next.said == Self.said.prefix(count + 1) + ["app started"])
      }
    }
  }

  @Test func whatTheAppWasInTheMiddleOfIsThere() async throws {
    try await inFolder { folder in
      let diary = opened(clock, in: folder)
      diary.note(.cameToFront)
      var next: Diary?
      _ = await diary.around(
        .send(.lock(.lockNow(from: .app))), { snapshot(at: clock.now) },
        carry: {
          diary.waitForFile()
          next = opened(clock, in: folder)
          return nil
        })
      #expect(next?.said.dropLast().last == "send lock.lockNow: not finished")
    }
  }

  /// However much of the file got there. No line is ever made up from a half one.
  @Test func aHalfLineIsSkipped() async throws {
    try await inFolder { folder in
      let diary = opened(clock, in: folder)
      for step in steps { await step(diary) }
      diary.waitForFile()
      let whole = try Data(contentsOf: file(folder))
      let inTheMiddle = "send lock.lockNow: not finished"
      var most = 0
      for length in 0...whole.count {
        let said = Line.read(whole.prefix(length)).map(\.said)
        let isOpen = said.last == inTheMiddle
        #expect(
          said == Array(Self.said.prefix(said.count))
            || isOpen && said.dropLast() == Self.said.prefix(said.count - 1))
        #expect(said.count >= most)
        most = said.count
      }
      // What comes after a half one is whole.
      try whole.dropLast(4).write(to: file(folder))
      _ = opened(clock, in: folder)
      let last = opened(clock, in: folder)
      #expect(last.said == Self.said.dropLast() + ["app started", "app started"])
    }
  }

  /// Also while the file is cut back: at each thing done to the disk, with that one half done.
  @Test func killedInTheMiddleOfAnyWriteTheFileIsStillGood() async throws {
    let line = Line(at: clock.now, words: "page tonight").written(1)
    let nearlyFull = Data(repeatElement(line, count: (DiaryFile.most - 200) / line.count).joined())
    for count in 1...14 {
      try await inFolder { folder in
        try nearlyFull.write(to: file(folder))
        let disk = KilledDisk(after: count)
        let diary = opened(clock, in: folder, disk)
        for step in steps { await step(diary) }
        diary.waitForFile()
        #expect(size(folder) <= DiaryFile.most)
        let kept = DiaryFile.read(in: folder, PhoneDisk()).map(\.said)
        let mine = Array(kept.drop { $0 == "page tonight" })
        #expect(kept.count - mine.count > 300, "the earlier ones went")
        let inTheMiddle = mine.last == "send lock.lockNow: not finished"
        #expect(
          mine.dropLast(inTheMiddle ? 1 : 0) == Self.said.prefix(mine.count - (inTheMiddle ? 1 : 0))
        )
      }
    }
  }

  @Test func itIsNeverLargerThanItMayBe() async throws {
    try await inFolder { folder in
      let diary = opened(clock, in: folder)
      for index in 0..<6000 {
        diary.add { _ in "step \(index)" }
        if index.isMultiple(of: 100) {
          diary.waitForFile()
          #expect(size(folder) <= DiaryFile.most)
        }
      }
      diary.waitForFile()
      #expect(size(folder) > DiaryFile.most / 3)
      let next = opened(clock, in: folder)
      #expect(size(folder) <= DiaryFile.most / 2 + 100)
      #expect(next.said.suffix(2) == ["step 5999", "app started"])
      #expect(next.said.count == Diary.most)
    }
  }

  @Test func aFullDiskStopsNothing() async throws {
    try await inFolder { folder in
      let diary = opened(clock, in: folder, BadDisk(isFull: true))
      for step in steps { await step(diary) }
      diary.waitForFile()
      #expect(diary.said == Self.said)
      #expect(!FileManager.default.fileExists(atPath: file(folder).path))
    }
  }

  /// What was there before isn't written over unseen, and what's new gets there once it can.
  @Test func lockedFilesAreTriedAgainAtTheNextStep() async throws {
    try await inFolder { folder in
      let before = opened(clock, in: folder)
      before.note(.cameToFront)
      before.waitForFile()
      let disk = SealedDisk()
      let diary = opened(clock, in: folder, disk)
      diary.note(.cameToFront)
      diary.waitForFile()
      #expect(diary.said == ["app started", "came to the front"])
      #expect(DiaryFile.read(in: folder, PhoneDisk()).count == 2)
      disk.isSealed.withLock { $0 = false }
      diary.note(.left)
      diary.waitForFile()
      let all = ["app started", "came to the front", "app started", "came to the front"]
      #expect(diary.said == all + ["left the app"])
      #expect(DiaryFile.read(in: folder, PhoneDisk()).map(\.said) == all + ["left the app"])
    }
  }

  @Test func whatIsntADiaryIsLeftOut() async throws {
    try await inFolder { folder in
      try Data([0xff, 0x00, 0x0a, 0x37, 0x3b]).write(to: file(folder))
      #expect(opened(clock, in: folder).said == ["app started"])
    }
  }

  /// Steps that were on their way when everything was deleted don't come back from the file.
  @Test func deletingEverythingForgetsTheEarlierRunsToo() async throws {
    try await inFolder { folder in
      _ = opened(clock, in: folder)
      let diary = clock.diary()
      diary.note(.started)
      diary.forget()
      diary.begin(in: folder, PhoneDisk())
      diary.waitForFile()
      #expect(diary.said == [])
    }
  }

  @Test func eachRunIsByItselfAndSaysHowItEnded() async throws {
    try await inFolder { folder in
      let crashed = opened(clock, in: folder)
      crashed.note(.cameToFront)
      crashed.add(isOpen: true) { _ in "send lock.lockNow" }
      crashed.waitForFile()
      _ = opened(clock, in: folder)
      let left = opened(clock, in: folder)
      left.note(.cameToFront)
      left.note(.left)
      left.add { _ in "file plan.json read" }
      left.waitForFile()
      let earlier = """
        An earlier run, ended without leaving: closed by iPhone, a crash or a freeze:
        2026-03-04
        00:20:00 app started
        00:20:00 came to the front
        00:20:00 send lock.lockNow: not finished

        An earlier run, ended before it came to the front: opened behind by iPhone, a crash or a freeze:
        2026-03-04
        00:20:00 app started

        An earlier run:
        2026-03-04
        00:20:00 app started
        00:20:00 came to the front
        00:20:00 left the app
        00:20:00 file plan.json read
        """
      let now = snapshot(at: clock.now)
      #expect(
        Diary.reportOfEarlierRuns(
          app: "0.4.2 (60)", iOS: "26.5", in: folder, PhoneDisk(), at: clock.now, now.calendar)
            == """
            WHAT HAPPENED
            Version 0.4.2 (60), iOS 26.5
            Taken 2026-03-04 00:20:00, clock +01:00
            The app didn't open, so how things stand isn't here.

            The last 8 steps:

            """ + earlier)
      let report = opened(clock, in: folder).report(
        StateNow(
          app: "", iOS: "", up: [], off: [], standingIn: [], files: [], snapshot: now))
      #expect(
        report.hasSuffix(
          "The last 9 steps:\n" + earlier + "\n\nThis run:\n2026-03-04\n00:20:00 app started"))
    }
  }

  /// What the thread that draws pays for a step. The number is printed, and only something far off fails.
  @Test func aStepCostsNextToNothing() async throws {
    try await inFolder { folder in
      let diary = opened(clock, in: folder)
      let step = Step.stage(.input(.tap("lock-now"), on: .tonight))
      let took = (0..<2000).map { _ in ContinuousClock().measure { diary.note(step) } }.sorted()
      func micro(_ part: Double) -> Double {
        took[Int(Double(took.count - 1) * part)] / .microseconds(1)
      }
      print("STEP median \(micro(0.5)) µs, 99 of 100 under \(micro(0.99)) µs, most \(micro(1)) µs")
      #expect(micro(0.5) < 1000)
    }
  }
}

/// A phone that was restarted and is unlocked later.
final class SealedDisk: Disk {
  let isSealed = Mutex(true)
  private var disk: BadDisk { BadDisk(isSealed: isSealed.withLock { $0 }) }
  func look(at url: URL) -> OnDisk { disk.look(at: url) }
  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    try disk.put(data, at: url, opens: opens, inBackup: inBackup)
  }
  func extend(_ url: URL, by data: Data, opens: Saved.Opens) throws {
    try disk.extend(url, by: data, opens: opens)
  }
  func move(_ url: URL, over other: URL) throws { try disk.move(url, over: other) }
  func copy(_ url: URL, to other: URL) throws { try disk.copy(url, to: other) }
  func changed(_ url: URL) -> Date? { nil }
  func remove(_ url: URL) throws { try disk.remove(url) }
  func names(in folder: URL) -> [String]? { nil }
  func keepOutOfBackup(_ url: URL) throws {}
  func make(folder: URL) throws {}
  func hold(_ url: URL, _ body: () -> Void) -> Bool { false }
}
