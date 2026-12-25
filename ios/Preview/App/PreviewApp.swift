import Next
import SwiftUI

@main
struct PreviewApp: App {
  var body: some Scene {
    WindowGroup {
      // The parts are given the time and the time zone, never ask for them; this host asks.
      NextRoot(timeZone: TimeZone.current.identifier, now: { Date() })
    }
  }
}
