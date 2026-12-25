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
          Section("Runs from TestFlight or Xcode") { rows(screenTime: false) }
          Section("Needs Screen Time: run from Xcode") { rows(screenTime: true) }
          Section {
            if let file = model.file { ShareLink("Share results", item: file) }
          } footer: {
            Text("A text file: the phone's model, its iOS version and what each test saw.")
          }
        }
        .navigationTitle("Phone test")
        .navigationDestination(for: Question.self) { QuestionPage(question: $0, model: model) }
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

    private func rows(screenTime: Bool) -> some View {
      ForEach(Question.allCases.filter { $0.needsScreenTime == screenTime }) { question in
        NavigationLink(value: question) {
          VStack(alignment: .leading) {
            Text(question.title)
            Text(model.verdict(question).result.rawValue)
          }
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
      TestLock.look()
      Journal.add("phone", facts())
      await Health.readIfBack()
      await Health.lookForDaylight()
      reload()
    }

    func reload() {
      extensions = Phone.extensions
      verdicts = Judge.verdicts(Journal.entries())
      file = Journal.report()
    }

    private func facts() -> [String: String] {
      UIDevice.current.isBatteryMonitoringEnabled = true
      let level = UIDevice.current.batteryLevel
      return [
        "model": Phone.model, "ios": Phone.system,
        "build": Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?",
        "battery": level < 0 ? "?" : "\(Int(level * 100))",
        "lowPower": ProcessInfo.processInfo.isLowPowerModeEnabled ? "1" : "0",
      ]
    }

    /// Writes an answer down and says so.
    func note(_ kind: String, _ fields: [String: String] = [:]) {
      Journal.add(kind, fields)
      said = "Written down."
      reload()
    }
  }
#endif
