#if os(iOS)
  import AlarmKit
  @preconcurrency import DeviceActivity
  @preconcurrency import FamilyControls
  import Foundation
  import HealthKit
  import PhoneTest
  import PhoneTestSharedDevice
  import Security
  import UIKit
  @preconcurrency import UserNotifications

  /// One thing the phone has to allow, and what it said.
  struct Check: Identifiable, Sendable {
    enum Answer: String, Sendable {
      case yes, no
      case cantTell = "can't-tell"
    }

    var id: String
    var answer: Answer
    var text: String

    init(_ id: String, _ answer: Answer, _ text: String = "") {
      self.id = id
      self.answer = answer
      self.text = text
    }

    var entry: Entry {
      var fields = ["answer": answer.rawValue]
      if !text.isEmpty { fields["text"] = text }
      return Entry(at: Date(), kind: "setup.\(id)", fields: fields)
    }
  }

  /// Every check stands alone and gives up after a while, so one that hangs or fails can't hide the
  /// others.
  /// Off the main thread: several of these wait on another process.
  enum SetupChecks {
    static let names = [
      "screenTime", "groupApp", "groupMonitor", "restart", "notifications", "health", "alarms",
      "keychain",
      "push",
    ]

    static func run(_ name: String, asking: Bool) async -> Check {
      await within(name, seconds: asking ? 90 : 20) {
        switch name {
        case "screenTime": await screenTime(asking)
        case "groupApp": groupApp()
        case "groupMonitor": await groupMonitor()
        case "restart": restart()
        case "notifications": await notifications(asking)
        case "health": await health(asking)
        case "alarms": await alarms(asking)
        case "keychain": keychain()
        default: await push()
        }
      }
    }

    private static func within(
      _ name: String, seconds: Int, _ work: @escaping @Sendable () async -> Check
    ) async -> Check {
      let (answers, continuation) = AsyncStream.makeStream(of: Check.self)
      Task { continuation.yield(await work()) }
      Task {
        try? await Task.sleep(for: .seconds(seconds))
        continuation.yield(Check(name, .cantTell, "no answer after \(seconds) s"))
      }
      for await first in answers { return first }
      return Check(name, .cantTell, "no answer")
    }

    private static func screenTime(_ asking: Bool) async -> Check {
      var failure = ""
      if asking {
        do {
          try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        } catch {
          failure = "\(error)"
        }
      }
      switch AuthorizationCenter.shared.authorizationStatus {
      case .approved: return Check("screenTime", .yes)
      case .denied: return Check("screenTime", .no, failure.isEmpty ? "denied" : failure)
      default:
        return failure.isEmpty
          ? Check("screenTime", .cantTell, "not asked yet") : Check("screenTime", .no, failure)
      }
    }

    private static func groupApp() -> Check {
      do {
        return try Journal.probeGroup()
          ? Check("groupApp", .yes)
          : Check("groupApp", .no, "iPhone gives no container for \(Journal.group)")
      } catch {
        return Check("groupApp", .no, "\(Journal.group): \(error.localizedDescription)")
      }
    }

    /// Wakes the monitor at once and waits for the line it writes into the App Group.
    private static func groupMonitor() async -> Check {
      let center = DeviceActivityCenter()
      let probe = DeviceActivityName("phonetest.probe")
      let calendar = Calendar.current
      let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
      let started = Date().addingTimeInterval(-2)
      center.stopMonitoring([probe])
      do {
        try center.startMonitoring(
          probe,
          during: DeviceActivitySchedule(
            intervalStart: calendar.dateComponents(parts, from: started),
            intervalEnd: calendar.dateComponents(parts, from: started.addingTimeInterval(960)),
            repeats: false))
      } catch {
        return Check("groupMonitor", .cantTell, "timer refused: \(error)")
      }
      defer { center.stopMonitoring([probe]) }
      for _ in 0..<15 {
        try? await Task.sleep(for: .seconds(1))
        let heard = Journal.entries().contains {
          $0.kind == "monitor.woke" && $0.at >= started.addingTimeInterval(-2)
        }
        if heard { return Check("groupMonitor", .yes) }
      }
      return Check("groupMonitor", .cantTell, "the monitor wrote nothing in 15 s")
    }

    /// The app reads the boot session id and the counter here; the monitor did when it was woken.
    private static func restart() -> Check {
      let app = BootSession.id()
      let counter = BootSession.counterError()
      let last = Journal.kept(String.self, as: "boot-session")
      if let id = app.id { Journal.keep(id, as: "boot-session") }
      var said = [
        "app: " + read(app.error, counter, same: app.id.flatMap { id in last.map { $0 == id } })
      ]
      let woke = Journal.entries().last {
        $0.kind == "monitor.woke" && $0.at >= Date().addingTimeInterval(-60)
      }
      var failed = app.id == nil || counter != 0
      var heard = false
      if let woke, let idError = woke.number("idError"),
        let counterError = woke.number("counterError")
      {
        heard = true
        failed = failed || idError != 0 || counterError != 0
        said.append(
          "monitor: " + read(Int32(idError), Int32(counterError), same: woke.flag("same")))
      } else {
        said.append("monitor: not heard")
      }
      let answer: Check.Answer = failed ? .no : heard ? .yes : .cantTell
      return Check("restart", answer, said.joined(separator: "; "))
    }

    private static func read(_ id: Int32, _ counter: Int32, same: Bool?) -> String {
      var words =
        id == 0 ? "id read" : "id refused, error \(id) \(String(cString: strerror(id)))"
      if let same { words += same ? ", same as last time" : ", not the same as last time" }
      return words
        + (counter == 0
          ? ", counter read"
          : ", counter refused, error \(counter) \(String(cString: strerror(counter)))")
    }

    private static func notifications(_ asking: Bool) async -> Check {
      let center = UNUserNotificationCenter.current()
      var failure = ""
      if asking {
        do {
          _ = try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
          failure = "\(error.localizedDescription)"
        }
      }
      switch await center.notificationSettings().authorizationStatus {
      case .authorized, .provisional, .ephemeral: return Check("notifications", .yes)
      case .denied: return Check("notifications", .no, failure.isEmpty ? "denied" : failure)
      default:
        return Check("notifications", .cantTell, failure.isEmpty ? "not asked yet" : failure)
      }
    }

    /// iPhone hides a refused read: it looks like no data, so only data found is a yes.
    private static func health(_ asking: Bool) async -> Check {
      guard HKHealthStore.isHealthDataAvailable() else {
        return Check("health", .no, "Health isn't available")
      }
      guard Bundle.main.object(forInfoDictionaryKey: "NSHealthShareUsageDescription") != nil else {
        return Check("health", .no, "NSHealthShareUsageDescription is missing")
      }
      let store = HKHealthStore()
      let sleep = HKCategoryType(.sleepAnalysis)
      do {
        if asking { try await store.requestAuthorization(toShare: [], read: [sleep]) }
        let query = HKSampleQueryDescriptor(
          predicates: [.categorySample(type: sleep)], sortDescriptors: [], limit: 1)
        let found = try await query.result(for: store)
        return found.isEmpty
          ? Check("health", .cantTell, "nothing read: none there, or not allowed")
          : Check("health", .yes)
      } catch let error as HKError where error.code == .errorAuthorizationNotDetermined {
        return Check("health", .cantTell, "not asked yet")
      } catch {
        return Check("health", .no, "\(error.localizedDescription)")
      }
    }

    private static func alarms(_ asking: Bool) async -> Check {
      guard Bundle.main.object(forInfoDictionaryKey: "NSAlarmKitUsageDescription") != nil else {
        return Check("alarms", .no, "NSAlarmKitUsageDescription is missing")
      }
      var failure = ""
      if asking {
        do {
          _ = try await AlarmManager.shared.requestAuthorization()
        } catch {
          failure = "\(error)"
        }
      }
      switch AlarmManager.shared.authorizationState {
      case .authorized: return Check("alarms", .yes)
      case .denied: return Check("alarms", .no, failure.isEmpty ? "denied" : failure)
      default: return Check("alarms", .cantTell, failure.isEmpty ? "not asked yet" : failure)
      }
    }

    /// Saves and removes one synced item. iPhone doesn't say whether iCloud Keychain is on.
    private static func keychain() -> Check {
      var item: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "phone-test.sync",
        kSecAttrSynchronizable as String: true,
      ]
      SecItemDelete(item as CFDictionary)
      item[kSecValueData as String] = Data("ok".utf8)
      let status = SecItemAdd(item as CFDictionary, nil)
      SecItemDelete(item as CFDictionary)
      guard status == errSecSuccess else {
        let words = SecCopyErrorMessageString(status, nil) as String? ?? ""
        return Check("keychain", .no, "\(status) \(words)")
      }
      return Check(
        "keychain", .cantTell, "a synced item saves; iPhone doesn't say if iCloud Keychain is on")
    }

    /// The app's delegate passes on what iPhone answers. The token is never read.
    @MainActor private static func push() async -> Check {
      let answer = Task { @MainActor () -> String? in
        for await note in NotificationCenter.default.notifications(named: .init("phonetest.push")) {
          return note.userInfo?["error"] as? String ?? ""
        }
        return nil
      }
      let giveUp = Task {
        try? await Task.sleep(for: .seconds(10))
        answer.cancel()
      }
      await Task.yield()
      UIApplication.shared.registerForRemoteNotifications()
      let error = await answer.value
      giveUp.cancel()
      switch error {
      case "": return Check("push", .yes)
      case .some(let words): return Check("push", .no, words)
      case nil:
        return UIApplication.shared.isRegisteredForRemoteNotifications
          ? Check("push", .yes) : Check("push", .cantTell, "iPhone didn't answer in 10 s")
      }
    }
  }
#endif
