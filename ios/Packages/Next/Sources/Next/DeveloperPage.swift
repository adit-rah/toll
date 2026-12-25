import Foundation
import Promises
import SetupPages
import Stage
import SwiftUI
import TryPages

/// What to try in this build, what isn't there yet, and what the lock says right now.
struct DeveloperPage: View {
  let host: any StageHost
  let tries: TryList

  private let toTry: KeyValuePairs = [
    "Setup, from the start": "Each answer is there again if you leave and come back.",
    "Lock now, on Tonight": "The chosen apps lock.",
    "It’s urgent, on a locked app": "Apps open.",
    "Call or text for help": "The call or message starts.",
    "Stop locking, below": "Apps open, and nothing locks until you turn it on again.",
  ]

  private let notBuilt = [
    "Sleep", "Friends", "Settings", "Mornings", "Vibration and a note when apps lock",
    "Sunday's answer is forgotten when the app closes",
  ]

  private var build: String {
    let info = Bundle.main.infoDictionary
    let version = info?["CFBundleShortVersionString"] as? String ?? "?"
    let number = info?["CFBundleVersion"] as? String ?? "?"
    return "Version \(version), build \(number)"
  }

  var body: some View {
    NavigationStack {
      List {
        Section("Try these, in order") {
          ForEach(toTry.map { $0 }, id: \.key) { what, happens in
            VStack(alignment: .leading) {
              Text(what)
              Text("Should happen: \(happens)")
            }
          }
        }
        Section {
          NavigationLink("See setup") {
            PageTrial(Scenario(page: .setup), clock: tries.now)
          }
        } footer: {
          Text("On made-up parts: it changes nothing on this iPhone.")
        }
        Section("Not built yet") { Text(notBuilt.joined(separator: ", ")) }
        Section("The lock right now") {
          TimelineView(.periodic(from: .now, by: 1)) { _ in
            let lock = host.snapshot().lock
            Text(verbatim: "\(lock.state), \(lock.apps) apps")
          }
          Button("Stop locking and open my apps") {
            Task { _ = await host.carryOut(.send(.lock(.pause(.chosen, until: nil)))) }
          }
        }
        Section {
          NavigationLink("Pages, people and the phone test") { tries }
          Text(build)
        }
        Section {
        } footer: {
          Text("Vesper built this one. Albedo came before.")
        }
      }
      .navigationTitle("For developers")
    }
  }
}
