#if os(iOS)
  import Foundation
  import PhoneTest
  import PhoneTestSharedDevice
  import SwiftUI
  import UIKit

  /// The setup page, with the other tests behind it: what the app's own list opens. It goes in the
  /// app's navigation stack.
  public struct PhoneTestHome: View {
    @State private var model = TestModel()

    public init() {}

    public var body: some View {
      SetupPage(model: model).task { await model.look() }
    }
  }

  /// One page for a render: `phone-test`, or `phone-test-<question>` (docs/renders.md).
  public struct PhoneTestRoot: View {
    let question: Question?
    @State private var model = TestModel()

    public init(scene: String) {
      question = Question(rawValue: String(scene.dropFirst("phone-test-".count)))
    }

    public var body: some View {
      NavigationStack {
        switch question {
        case .setup: SetupPage(model: model)
        case let question?: QuestionPage(question: question, model: model)
        case nil: TestList(model: model)
        }
      }
      .task { await model.look() }
    }
  }

  struct TestList: View {
    let model: TestModel

    var body: some View {
      List {
        Section("Locks nothing") { rows(locks: false) }
        Section("Locks apps, for 15 minutes at most") {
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
      .task { await model.look() }
    }

    private func rows(locks: Bool) -> some View {
      ForEach(Question.allCases.filter { $0.locks == locks && $0 != .setup }) { question in
        NavigationLink {
          QuestionPage(question: question, model: model)
        } label: {
          VStack(alignment: .leading) {
            Text(question.title)
            Text(model.verdict(question).result.rawValue)
          }
        }
      }
    }
  }

  extension View {
    /// What the phone test has to hear wherever the person is: its link, and the app coming back.
    public func phoneTestListening() -> some View { modifier(Listening()) }
  }

  private struct Listening: ViewModifier {
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
      content
        .onChange(of: phase) { _, now in
          if now == .active { Task { await PhoneTestLaunch.cameBack() } }
        }
        .onOpenURL { url in
          guard url.scheme == "phonetest" else { return }
          Journal.add("link.opened", ["after": url.fragment == "a-b-c" ? "1" : "0"])
        }
    }
  }

  /// Call when the app starts, in the foreground or not: it ends a test lock that is over or has no
  /// record, and hears the launches iPhone makes for a place.
  @MainActor
  public enum PhoneTestLaunch {
    public static func resume() {
      // Never on the main thread: the app opens whatever Screen Time or the files do.
      Task.detached { TestLock.look() }
      Task { await Places.shared.watch() }
    }

    static func cameBack() async {
      await Task.detached { TestLock.look() }.value
      await Health.readIfBack()
      await Health.lookForDaylight()
    }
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
      let fields = facts.fields
      await Task.detached {
        TestLock.look()
        Journal.add("phone", fields)
      }.value
      await Health.readIfBack()
      await Health.lookForDaylight()
      await refresh()
    }

    func reload() {
      Task { await refresh() }
    }

    /// The whole file is read and judged off the main thread, so the page draws first.
    private func refresh() async {
      let read = await Task.detached {
        (Phone.extensions, Judge.verdicts(Journal.entries()), Journal.report())
      }.value
      (extensions, verdicts, file) = read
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
