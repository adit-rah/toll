import Foundation
import Promises
import Testing

@testable import SavedFiles

/// Everything the app writes is on the list, and everything on the list is written.
struct AuditTests {
  private static let found = Result { try Scan.everything(in: Scan.ios) }
  private static func audit() throws -> Audit { Audit(sources: try found.get()) }

  @Test func theListIsTheWholeTruth() throws {
    let audit = try Self.audit()
    #expect(audit.sources.count > 100)
    let faults = audit.faults()
    #expect(faults.isEmpty, "\(faults.joined(separator: "\n"))")
  }

  /// Each way of writing something nobody listed.
  @Test(arguments: [
    "try data.write(to: url)", "try Data().write( to: url, options: .atomic)",
    "text.write(toFile: path, atomically: true, encoding: .utf8)",
    "let h = try FileHandle(forWritingTo: url)", "m.createFile(atPath: p, contents: nil)",
    "try FileManager.default.copyItem(at: a, to: b)", "rename(a, b)",
    "UserDefaults.standard.set(true, forKey: \"new\")", "@AppStorage(\"new\") var on = false",
    "SecItemAdd(q as CFDictionary, nil)", "let s = ManagedSettingsStore(named: .init(\"new\"))",
    "try DeviceActivityCenter().startMonitoring(name, during: s)",
    "let m = await CLMonitor(\"new\")",
    "let r = UNNotificationRequest(identifier: \"new\", content: c, trigger: nil)",
    "try await AlarmManager.shared.schedule(id: id, configuration: c)",
    "try BGTaskScheduler.shared.submit(request)", "let r = EKReminder(eventStore: s)",
    "let a = try Activity<Night>.request(attributes: a, content: c)",
    "StaticConfiguration(kind: \"new\", provider: p) { _ in }",
    "let s = SavedStore<Int>(.plan, in: folder)", "let u = AppGroup.file(\"new\")",
    "let f = files.open(.plan, in: folder, format: Format<Int>())",
  ])
  func aWriteNobodyListedFails(_ line: String) throws {
    var audit = try Self.audit()
    audit.sources.append(try Scan.source("Packages/New/Sources/New/A.swift", line + "\n"))
    #expect(audit.faults().contains { $0.hasPrefix("Packages/New/Sources/New/A.swift could") })
  }

  @Test func oneMoreWriteInAKnownFileFails() throws {
    var audit = try Self.audit()
    let path = "Packages/PlanEngine/Sources/PlanEngineDevice/PlanFile.swift"
    let index = try #require(audit.sources.firstIndex { $0.path == path })
    audit.sources[index] = try Scan.source(
      path, audit.sources[index].code + "\ntry? data.write(to: other)\n")
    #expect(audit.faults() == ["\(path) makes 3 writes, and the table says 2"])
  }

  /// It only looked for a folder, and now it writes there.
  @Test func aReaderThatWritesFails() throws {
    var audit = try Self.audit()
    let path = "Packages/SavedFiles/Sources/SavedFilesDevice/Folders+Phone.swift"
    let index = try #require(audit.sources.firstIndex { $0.path == path })
    audit.sources[index] = try Scan.source(
      path, audit.sources[index].code + "\ntry? data.write(to: other)\n")
    #expect(audit.faults() == ["\(path) only looked, and writes now"])
  }

  @Test func aNameNobodyListedFails() throws {
    var audit = try Self.audit()
    audit.sources.append(
      try Scan.source("Packages/New/Sources/New/A.swift", "let n = \"diary.json\"\n"))
    #expect(
      audit.faults() == [
        "Packages/New/Sources/New/A.swift names diary.json, which isn't on the list"
      ])
  }

  @Test func whatNobodyWritesFails() throws {
    var audit = try Self.audit()
    audit.list.append(
      Saved(SavedFile("diary.json", holds: "", writer: .app, kept: .untilDeleted), .kept))
    #expect(audit.faults() == ["nothing writes kept/diary.json"])
    var gone = try Self.audit()
    gone.sources.removeAll {
      $0.path.hasSuffix("/PlanFile.swift") || $0.path.hasSuffix("/GatedPlan.swift")
    }
    #expect(gone.faults().contains("nothing writes kept/plan.json"))
  }

  @Test func aWaitEndsByItself() throws {
    var audit = try Self.audit()
    // As if the file's writer weren't written yet, waited for under a name nothing has.
    let written = try #require(
      audit.writers.firstIndex { $0.writes.contains("kept/messages.json") })
    let writer = audit.writers[written]
    audit.writers[written] = Writer(
      writer.path, writer.calls, writer.writes.subtracting(["kept/messages.json"]))
    audit.waiting.append(
      Writer.Waiting(until: .words("Notekeeper("), writes: ["kept/messages.json"]))
    #expect(!audit.faults().contains("nothing writes kept/messages.json"))
    audit.sources.append(
      try Scan.source("Packages/Next/Sources/Next/A.swift", "let m = Notekeeper(history: h)\n"))
    #expect(audit.faults() == ["nothing writes kept/messages.json"])
  }

  /// The lock is here, so nothing waits for it.
  @Test(arguments: [
    ("SharedFolder.swift", "kept/lock.json"), ("AppleScreenTime.swift", "timers/night."),
  ])
  func theLocksWriterIsDemanded(_ file: String, _ name: String) throws {
    var audit = try Self.audit()
    let path = "Packages/Lock/Sources/LockDevice/\(file)"
    #expect(audit.sources.contains { $0.path == path })
    audit.sources.removeAll { $0.path == path }
    #expect(audit.faults().contains("nothing writes \(name)"))
    // Nor with the whole part gone.
    audit.sources.removeAll { $0.path.hasPrefix("Packages/Lock/Sources/LockDevice/") }
    #expect(audit.faults().contains("nothing writes \(name)"))
  }

  /// Gifts are written now, so there's no wait left: with the code that writes them gone, it's a fault.
  @Test func givenWindowsHaveAWriter() throws {
    var audit = try Self.audit()
    #expect(audit.faults() == [])
    audit.sources.removeAll {
      $0.path == "Packages/Shop/Sources/ShopStore/CloudKeychain.swift"
    }
    #expect(audit.faults().contains("nothing writes iCloudKeychain/window-gift."))
  }

  @Test func aCommentOrASentenceIsNoWrite() throws {
    let source = try Scan.source(
      "A.swift",
      """
      // data.write(to: url) into "old.json"
      let words = "SecItemAdd(now)" /* CLMonitor( */
      """)
    #expect(source.calls == 0 && source.fileNames.isEmpty)
  }
}
