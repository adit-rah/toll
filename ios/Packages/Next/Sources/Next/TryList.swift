import PhoneTestDevice
import SwiftUI
import TryPages

/// Everything that can be tried, each saying what's real and what's a stand-in.
struct TryList: View {
  let timeZone: String
  let now: @Sendable () -> Date
  let endOldLock: @Sendable () async -> Bool
  @State private var ended: Bool?
  @State private var ending = false

  private let windows: KeyValuePairs = [
    "Rooftops, 8:30 pm": "window-roofs-2030",
    "Rooftops, locked": "window-roofs-2340",
    "Open sea, 8:30 pm": "window-sea-2030",
    "Open sea, locked": "window-sea-2340",
    "Plain sky, 8:30 pm": "window-plain-2030",
    "Widget sizes": "window-widgets",
    "How friends’ windows look": "window-friends",
  ]

  private let pages: KeyValuePairs<String, DemoScene> = [
    "Tonight": .home,
    "Tonight, locked": .locked,
    "A setup question": .question,
    "Your plan": .plan,
    "Friends": .friends,
    "Settings": .settings,
    "Every part": .parts,
  ]

  var body: some View {
    NavigationStack {
      List {
        Section {
          NavigationLink("Is my iPhone set up right?") { PhoneTestHome() }
        }
        Section {
          NavigationLink("Try the whole app") {
            PageTrial(Scenario(page: .tonight), clock: now)
          }
          NavigationLink("Every page") { PageBrowser(now: now) }
        } footer: {
          Text("Real: the screens that are built. Stand-in: everything behind them.")
        }
        Section {
          NavigationLink("The app, with real parts") { RealPages(now: now) }
        } footer: {
          Text("Real: the plan and messages once the lock is in. Stand-in: the lock. No app locks.")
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
        Section {
          ForEach(pages, id: \.value) { name, scene in
            NavigationLink(name) {
              PagesDemo(scene: scene)
            }
          }
        } header: {
          Text("Pages")
        } footer: {
          Text(
            "Real: how pages are drawn and move. Made up: what they say, and every button’s effect."
          )
        }
        Section {
          ForEach(windows, id: \.value) { name, scene in
            NavigationLink(name) { WindowScene(scene, runs: true) }
          }
        } header: {
          Text("Windows")
        } footer: {
          Text("Real: the drawing and how it moves. Made up: the night, 23 December in Toronto.")
        }
        Section {
          Button("End the old lock") {
            ending = true
            Task {
              ended = await endOldLock()
              ending = false
            }
          }
          .disabled(ending || ended == true)
          if let ended {
            Text(ended ? "Done. Nothing is locked." : "That didn't finish. Tap again.")
          }
        } footer: {
          Text(
            "Unlocks apps the earlier version locked and stops its timers. What it saved stays.")
        }
      }
      .navigationTitle("Next")
    }
  }
}
