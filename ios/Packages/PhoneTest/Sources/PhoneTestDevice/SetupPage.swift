#if os(iOS)
  import PhoneTest
  import PhoneTestSharedDevice
  import SwiftUI

  struct SetupPage: View {
    let model: TestModel
    @State private var checks: [String: Check] = [:]
    @State private var running = false
    @State private var report = Report.header

    var body: some View {
      List {
        Section {
          Text(Question.setup.whatToDo)
          Button("Ask and check") { Task { await run(asking: true) } }
            .disabled(running)
          // Text, not a file, so it can be shared when nothing can be written.
          ShareLink("Share results", item: report)
        }
        Section {
          ForEach(SetupChecks.names, id: \.self) { name in
            VStack(alignment: .leading) {
              Text("\(title(name)): \(shown(checks[name]?.answer))")
              if let text = checks[name]?.text, !text.isEmpty {
                Text(text).textSelection(.enabled)
              }
            }
          }
        }
        Section {
          NavigationLink("Other phone tests") { TestList(model: model) }
        }
      }
      .navigationTitle(Question.setup.title)
      .navigationBarTitleDisplayMode(.inline)
      .task { await run(asking: false) }
    }

    /// What's on file, plus this page's answers in case the file couldn't take them.
    private func gather() async {
      let phone = model.facts
      let answers = SetupChecks.names.compactMap { checks[$0]?.entry }
      report = await Task.detached {
        Report.file([phone] + Journal.entries().filter { !$0.kind.hasPrefix("setup.") } + answers)
      }.value
    }

    private func run(asking: Bool) async {
      guard !running else { return }
      running = true
      defer { running = false }
      // One at a time: iPhone shows one question at a time.
      for name in SetupChecks.names {
        let check = await SetupChecks.run(name, asking: asking)
        checks[name] = check
        await Task.detached {
          Journal.add(check.entry.kind, check.entry.fields)
          if name == "groupMonitor" && check.answer == .yes { TestLock.monitorHeard() }
        }.value
        await gather()
      }
      model.reload()
    }

    private func shown(_ answer: Check.Answer?) -> String {
      switch answer {
      case .yes: "yes"
      case .no: "no"
      case .cantTell: "can't tell"
      case nil: "checking"
      }
    }

    private func title(_ name: String) -> String {
      switch name {
      case "screenTime": "Screen Time permission"
      case "groupApp": "App Group, read by the app"
      case "groupMonitor": "App Group, read by the monitor"
      case "restart": "Telling a restart from a clock change"
      case "notifications": "Notifications"
      case "health": "Health"
      case "alarms": "Alarms"
      case "keychain": "iCloud Keychain"
      default: "Push"
      }
    }
  }
#endif
