#if os(iOS)
  import Foundation
  import PhoneTest
  import PhoneTestSharedDevice
  import SwiftUI
  import UIKit

  /// The buttons of the questions that need no Screen Time.
  struct OpenButtons: View {
    let question: Question
    let model: TestModel
    @State private var time = Date()

    var body: some View {
      switch question {
      case .alarms: alarms
      case .note:
        Button("Send one in 30 seconds") { say { await Notes.sendQuietly() } }
        Button("The screen stayed dark") { answer(lit: false) }
        Button("The screen lit up") { answer(lit: true) }
      case .link:
        if hasScheme {
          Button("Copy the link") {
            UIPasteboard.general.string = "phonetest://open#a-b-c"
            model.said = "Copied."
          }
        } else {
          Text("This build has no link of its own, so this can't run.")
        }
      case .health:
        Button("Allow Health, then read while locked") {
          Task {
            guard await Health.ask() else {
              model.said = "This build can't ask for Health."
              return
            }
            model.said = "Lock the phone now."
            await Health.readWhileLocked()
            model.said = "Done. Unlock and come back."
            model.reload()
          }
        }
      case .daylight:
        Button("I'm back from 5 minutes outside") {
          Task {
            _ = await Health.ask()
            Health.walked()
            model.said = "Written down. Open this page again later."
            await Health.lookForDaylight()
            model.reload()
          }
        }
        Button("Look now") { Task { await model.look() } }
      case .place:
        Button("Watch the place I'm in") { say { await Places.shared.setHere() } }
        Button("Stop watching") {
          say {
            await Places.shared.stop()
            return "Stopped."
          }
        }
      default: EmptyView()
      }
    }

    @ViewBuilder private var alarms: some View {
      Button("Set 5, ten minutes apart") {
        say { await Alarms.set((0..<5).map { Date().addingTimeInterval(300 + 600 * Double($0)) }) }
      }
      DatePicker("Each morning at", selection: $time, displayedComponents: .hourAndMinute)
      Button("Set the next 7 mornings") { say { await Alarms.set(mornings) } }
      Button("One rang on time, if it isn't counted") { model.note("alarms.rangOnTime") }
      Button("One rang late") { model.note("alarms.rangLate") }
      Button("One didn't ring") { model.note("alarms.didNotRing") }
      Button("Cancel all alarms") {
        Alarms.cancelAll()
        model.said = "Cancelled."
      }
    }

    private var mornings: [Date] {
      let calendar = Calendar.current
      let parts = calendar.dateComponents([.hour, .minute], from: time)
      var day = Date()
      return (0..<7).compactMap { _ in
        guard let next = calendar.nextDate(after: day, matching: parts, matchingPolicy: .nextTime)
        else { return nil }
        day = next
        return next
      }
    }

    private var hasScheme: Bool {
      let types = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]]
      return types?.contains {
        ($0["CFBundleURLSchemes"] as? [String])?.contains("phonetest") == true
      }
        ?? false
    }

    private func answer(lit: Bool) {
      Task {
        await Notes.answer(lit: lit)
        model.said = "Noted."
        model.reload()
      }
    }

    private func say(_ work: @escaping @MainActor () async -> String) {
      Task {
        model.said = await work()
        model.reload()
      }
    }
  }
#endif
