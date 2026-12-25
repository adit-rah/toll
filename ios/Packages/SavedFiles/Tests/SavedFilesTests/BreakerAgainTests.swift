import Foundation
import Testing

@testable import SavedFiles

/// Deleting that's stopped anywhere, and writes in words nobody would think to look for.
struct BreakerAgainTests {
  typealias D = DeleteTests

  /// Each of these keeps something, in words the parts could well use.
  @Test(arguments: [
    // A list in the angle brackets.
    "let s = SavedStore<[Night]>(.plan, in: folder)",
    "let s: SavedStore<Night> = try #require(.init(.plan, in: folder))",
    // One more bracket than the check counts.
    "UserDefaults.standard.set(try? JSONEncoder().encode(Night(at: now())), forKey: \"asleepAt\")",
    "UserDefaults.standard.setPersistentDomain([\"asleepAt\": now], forName: app)",
    "_isOn = AppStorage(wrappedValue: false, \"asleepAt\")",
    "WindowGroup { Root() }.modelContainer(for: Night.self)",
    "let alarms = AlarmManager.shared\ntry await alarms.schedule(id: id, configuration: c)",
    "let tasks = BGTaskScheduler.shared\ntry tasks.submit(request)",
    "try await CSSearchableIndex.default().indexSearchableItems([item])",
    "try await health.save(HKCategorySample(type: t, value: 0, start: a, end: b))",
  ])
  func whoeverCouldWriteIsSeen(_ line: String) throws {
    var audit = Audit(sources: try Scan.everything(in: Scan.ios))
    audit.sources.append(try Scan.source("Packages/New/Sources/New/A.swift", line + "\n"))
    #expect(!audit.faults().isEmpty)
  }

  enum Stop: CaseIterable { case disk, phone }

  /// Stopped anywhere, on a disk that's full or not, with internet or without, and opened again for
  /// days: the old things go, the new ones stay, and the old box is closed in the end.
  @Test(arguments: [true, false], [true, false])
  func stoppedAnywhereAndOpenedDaysLater(isOnline: Bool, isFull: Bool) async throws {
    for stop in Stop.allCases {
      // Stopped before the disk's first step, nobody ever asked.
      for first in (stop == .disk ? 1 : 0)...40 {
        for second in [nil, 1, 2, 3, 5, 8, 13] as [Int?] {
          try await run(stop, first, second, isOnline: isOnline, isFull: isFull)
        }
      }
    }
  }

  private func run(_ stop: Stop, _ first: Int, _ second: Int?, isOnline: Bool, isFull: Bool)
    async throws
  {
    let note: Comment = "\(stop) \(first) \(String(describing: second)) \(isOnline) \(isFull)"
    let disk = D.full()
    let old = Set(disk.files.keys).subtracting([D.ready])
    let (delete, phone) = try D.make(disk)
    phone.change { $0.isOnline = isOnline }

    func arm(_ at: Int?) {
      disk.set(isFull && stop == .phone ? .full : .none)
      phone.change { $0.dies = nil }
      guard let at else { return }
      switch stop {
      case .disk: disk.set(.stopsAt(at + 1))
      case .phone: phone.change { $0.dies = $0.done.count + at }
      }
    }
    arm(first)
    var result: EraseResult? = await delete.start(at: D.now)
    // A result nobody saw, because it died.
    func isDead() -> Bool {
      switch stop {
      case .disk: disk.look(at: URL(filePath: "/nowhere")) == .shut
      case .phone: phone.now.dies.map { phone.now.done.count >= $0 } ?? false
      }
    }
    var new = false
    func startAgain() {
      guard !isDead(), !new, result?.canStartAgain ?? true else { return }
      #expect(phone.now.left.subtracting([.box]).isEmpty && !phone.now.isLocked, note)
      new = true
      disk.put("new", at: "/shared/kept/plan.json")
    }
    startAgain()
    for (day, dies) in [(1, second), (3, nil), (5, nil), (9, nil)] as [(Double, Int?)] {
      if day == 5 { phone.change { $0.isOnline = true } }
      arm(dies)
      result = await delete.goOn(at: D.now + day * 86_400)
      startAgain()
      if new {
        #expect(
          disk.files["/shared/kept/plan.json"]?.data == Data("new".utf8), "\(note) day \(day)")
      }
    }
    #expect(phone.now.left.isEmpty && !phone.now.boxKeys && !phone.now.isLocked, note)
    let left = Set(disk.files.keys).intersection(old).subtracting(["/shared/kept/plan.json"])
    #expect(left.isEmpty, "\(note) \(left.sorted())")
    #expect(disk.files["/shared/erasing.json"] == nil, note)
  }
}
