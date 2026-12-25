import SwiftUI

@main struct ProbeApp: App {
  init() { Probe.start }
  var body: some Scene { WindowGroup { ProbeRoot() } }
}

struct ProbeRoot: View {
  var body: some View {
    ProbeClock(Probe.outer, 0) { date in
      switch Probe.wrap {
      case "tabs":
        TabView {
          NavigationStack { inside(date) }.tabItem { Text("One") }
          Text("Two").tabItem { Text("Two") }
        }
      case "apart": Apart()
      default: inside(date)
      }
    }
  }

  private func inside(_ date: Date) -> some View {
    VStack {
      Text(date, style: .time)
      ProbeClock(Probe.inner, 1) { Text($0, style: .time) }
    }
  }
}

/// Takes nothing, so SwiftUI has no reason to redraw it when what's around it does.
struct Apart: View {
  var body: some View { ProbeClock(Probe.inner, 1) { Text($0, style: .time) } }
}
