import RunningApp
import Stage
import SwiftUI

/// The last steps and how things stand, to read and to send.
struct WhatHappened: View {
  let host: any StageHost
  @State private var report: String?

  var body: some View {
    List {
      if let report {
        Section {
          ShareLink("Send the report", item: report)
        } footer: {
          Text(
            "It has the pages and buttons by name, the times, and which files are there. "
              + "It has nothing you typed or answered, and no names of people or apps.")
        }
        Section { Text(verbatim: report).textSelection(.enabled) }
      } else {
        ProgressView()
      }
    }
    .navigationTitle("What happened")
    .task { report = await AppRun.report(host.snapshot()) }
  }
}
