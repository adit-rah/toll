import SwiftUI

/// Everything in this copy that can be tried, each saying what's real and what's a stand-in.
struct TryList: View {
  let timeZone: String
  let now: @Sendable () -> Date

  var body: some View {
    NavigationStack {
      List {
        Section {
          Text("This copy can't lock apps. It runs on a stand-in lock and saves nothing.")
        }
        Section("What you can try") {
          NavigationLink {
            LockTrial(timeZone: timeZone, now: now)
          } label: {
            VStack(alignment: .leading) {
              Text("The lock, for a made-up person")
              Text("Real: the screen and your clock. Stand-in: the lock. No app is locked.")
            }
          }
        }
      }
      .navigationTitle("Next")
    }
  }
}
