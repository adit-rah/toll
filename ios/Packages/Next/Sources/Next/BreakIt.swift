import Foundation
import SwiftUI

/// Breaks the app for real, to see what it does the next times it's opened.
struct BreakIt: View {
  var body: some View {
    Section {
      Button("Crash the app now") { fatalError("Asked for on the list") }
      Button("Freeze the app now") { while true { Thread.sleep(forTimeInterval: 60) } }
    } header: {
      Text("When the app breaks")
    } footer: {
      Text(
        "Real. Tap one within 5 seconds of opening the app, and swipe a frozen app away. After 2 in a row, the next opening is a plain page with the ways out."
      )
    }
  }
}
