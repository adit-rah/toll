#if os(iOS)
  import Foundation
  import PhoneTest
  import PhoneTestSharedDevice
  import SwiftUI
  import UIKit

  /// The list of questions. `scene` is what follows `new-` in a launch argument: `phone-test`, or
  /// `phone-test-<question>` to open one page.
  public struct PhoneTestRoot: View {
    @State private var path: [Question]
    @State private var model = TestModel()
    @Environment(\.scenePhase) private var phase

    public init(scene: String) {
      let question = Question(rawValue: String(scene.dropFirst("phone-test-".count)))
      _path = State(initialValue: question.map { [$0] } ?? [])
    }

    public var body: some View {
      NavigationStack(path: $path) {
        List {
          Section("Start here") { row(.setup) }
          Section("Locks nothing") { rows(locks: false) }
          Section("Locks apps, never for more than 15 minutes") {
            rows(locks: true)
            Button("End all test locks") { model.endAll() }
            if !model.said.isEmpty { Text(model.said) }
          }
          Section {
            if let file = model.file { ShareLink("Share results", item: file) }
          } footer: {
            Text("A text file: the phone's model, its iOS version and what each test saw.")
          }
        }
        .navigationTitle("Phone test")
        .navigationDestination(for: Question.self) { question in
          if question == .setup {
            SetupPage(model: model)
          } else {
            QuestionPage(question: question, model: model)
          }
        }
      }
      .task {
        await PhoneTestLaunch.watch()
        await model.look()
      }
      .onChange(of: phase) { _, now in
        if now == .active { Task { await model.look() } }
      }
      .onOpenURL { url in
        guard url.scheme == "phonetest" else { return }
        Journal.add("link.opened", ["after": url.fragment == "a-b-c" ? "1" : "0"])
        model.reload()
      }
    }

    private func rows(locks: Bool) -> some View {
      ForEach(Question.allCases.filter { $0.locks == locks && $0 != .setup }) { row($0) }
    }

    private func row(_ question: Question) -> some View {
      NavigationLink(value: question) {
        VStack(alignment: .leading) {
          Text(question.title)
          Text(model.verdict(question).result.rawValue)
        }
      }
    }
  }

  /// Call from the app's `init`, so that a launch iPhone makes in the background is heard.
  public enum PhoneTestLaunch {
    public static func resume() {
      Task { await watch() }
    }

    static func watch() async { await Places.shared.watch() }
  }

  @MainActor
  @Observable
  final class TestModel {
    private(set) var verdicts: [Verdict] = []
    private(set) var file: URL?
    private(set) var extensions: Set<ExtensionKind> = []
    var said = ""

    func verdict(_ question: Question) -> Verdict {
      verdicts.first { $0.question == question } ?? Verdict(question, .cantTell, "not run")
    }

    func look() async {
      // After the app's own launch work, which may stop a timer this would start again.
      try? await Task.sleep(for: .seconds(2))
      TestLock.look()
      Journal.add("phone", facts.fields)
      await Health.readIfBack()
      await Health.lookForDaylight()
      reload()
    }

    func reload() {
      extensions = Phone.extensions
      verdicts = Judge.verdicts(Journal.entries())
      file = Journal.report()
    }

    var facts: Entry {
      UIDevice.current.isBatteryMonitoringEnabled = true
      let level = UIDevice.current.batteryLevel
      let fields = [
        "model": Phone.model, "ios": Phone.system,
        "build": Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?",
        "battery": level < 0 ? "?" : "\(Int(level * 100))",
        "lowPower": ProcessInfo.processInfo.isLowPowerModeEnabled ? "1" : "0",
      ]
      return Entry(at: Date(), kind: "phone", fields: fields)
    }

    func endAll() {
      TestLock.endAll()
      said = "All test locks are off."
      reload()
    }

    /// Writes an answer down and says so.
    func note(_ kind: String, _ fields: [String: String] = [:]) {
      Journal.add(kind, fields)
      said = "Written down."
      reload()
    }
  }
#endif
