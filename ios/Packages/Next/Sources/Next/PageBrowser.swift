import AllPages
import Promises
import StandIns
import SwiftUI
import TryPages

/// Any page of the app, for any made-up person, at any hour and in any state of the lock.
struct PageBrowser: View {
  let now: @Sendable () -> Date
  @State private var person = People.losesTrack.id
  @State private var hour = 18
  @State private var state: Scenario.State?

  var body: some View {
    List {
      Section("The moment") {
        Picker("Person", selection: $person) {
          ForEach(People.all) { Text($0.id).tag($0.id) }
        }
        Picker("Hour", selection: $hour) {
          ForEach(0..<24, id: \.self) { Text(String(format: "%02d:00", $0)).tag($0) }
        }
        Picker("Lock", selection: $state) {
          Text("As the hour has it").tag(Scenario.State?.none)
          ForEach(Scenario.State.allCases, id: \.self) { Text($0.rawValue).tag(Optional($0)) }
        }
      }
      Section("Pages") {
        if AllPages.ids.isEmpty { Text("No feature has added its pages yet.") }
        ForEach(AllPages.ids, id: \.self) { id in
          NavigationLink(id.rawValue) { PageTrial(scenario(id), clock: now) }
        }
      }
    }
    .navigationTitle("Every page")
  }

  private func scenario(_ page: PageID) -> Scenario {
    var scenario = Scenario(page: page)
    scenario.person = person
    scenario.time = TimeOfDay(hour, 0)
    scenario.state = state
    return scenario
  }
}
