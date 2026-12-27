import AllPages
import Foundation
import Guess
import Promises
import SavedFiles
import SavedFilesDevice
import SetupPages
import Stage
import Start
import StartDevice
import StartKeepers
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

  /// Pages that are only a name, parts that something stands in for, and one that would look built.
  private var notBuilt: [String] {
    let drawn = Set(AllPages.features.flatMap { $0.pages })
    let pages = NotBuilt.pages.filter { !drawn.contains($0) }.map(\.rawValue).sorted()
    return pages.map { $0.replacing("-", with: " ") }
      + AppPart.standingIn.map { "\($0.rawValue) (something stands in for it)" }
      + ["vibration and a note when apps lock"]
  }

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
          NavigationLink("What happened") { WhatHappened(host: host) }
        } footer: {
          Text("For when something went wrong: the last steps, as a report you can send.")
        }
        Section {
          NavigationLink("See setup") {
            PageTrial(Scenario(page: .setup), clock: tries.now)
          }
        } footer: {
          Text("On made-up parts: it changes nothing on this iPhone.")
        }
        Section("Not built yet") { Text(notBuilt.joined(separator: ", ")) }
        Section("Tonight\u{2019}s guess") { GuessRows() }
        Section {
          ReplayRows(nights: host.started.plan?.nightsRead() ?? [])
        } header: {
          Text("The guess on nights that have been")
        } footer: {
          Text("Each night guessed only from the ones before it.")
        }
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

/// What's been written down of each evening's guess. Only read here.
private struct GuessRows: View {
  var body: some View {
    let book =
      Folders.onPhone(isApp: true).flatMap {
        NextLaunch.files?.open(.guesses, in: $0.kept, format: Format(new: GuessBook()))?.read()
          .value
      } ?? GuessBook()
    let score = Score(book)
    if let tonight = book[Night(containing: .now, in: .current)]?.guess {
      Text(verbatim: "Asleep \(range(tonight.asleep))")
      Text(verbatim: "Awake \(range(tonight.wake))")
      Text(verbatim: "Made from \(tonight.from.rawValue)")
    } else {
      Text("No guess for tonight yet")
    }
    ScoreRows(score: score)
    Text(verbatim: "May be used: \(score.mayBeUsed ? "yes" : "no")")
  }

  private func range(_ likely: Likely) -> String {
    "\(clock(likely.middle)), from \(clock(likely.low)) to \(clock(likely.high))"
  }

  private func clock(_ afterNoon: Int) -> String {
    let minute = ((afterNoon + 720) % 1440 + 1440) % 1440
    return String(format: "%d:%02d", minute / 60, minute % 60)
  }
}

private struct ScoreRows: View {
  let score: Score
  var body: some View {
    Text(verbatim: "Scored nights, of the last 30: \(score.nights)")
    if score.nights > 0 {
      Text(verbatim: "Typical miss: \(score.typicalMiss) minutes")
      Text(verbatim: "Middle of 14 nights misses by: \(score.rivalMiss) minutes")
      Text(verbatim: "Fell asleep in range: \(score.asleepInRange) of \(score.nights)")
      Text(verbatim: "Woke in range: \(score.wakeInRange) of \(score.nights)")
    }
  }
}

/// How the guess would have done on the nights already in Health, so nobody waits a month to know.
private struct ReplayRows: View {
  let nights: [SleepDay]
  @State private var score: Score?

  var body: some View {
    Group {
      if let score { ScoreRows(score: score) } else { Text("Working it out") }
    }
    .task {
      let nights = nights
      score = await Task.detached {
        Score(GuessBook.replayed(nights, until: .now, calendar: .current))
      }.value
    }
  }
}
