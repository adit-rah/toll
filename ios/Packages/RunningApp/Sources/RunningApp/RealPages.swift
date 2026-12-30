import AllPages
import Look
import Observation
import Pages
import Promises
import SetupPages
import Stage
import StageRules
import Start
import StartDevice
import StartKeepers
import SwiftUI
import UIKit
import WidgetsDevice
import Words

/// The app: the pages of every feature over its own parts. Whatever is still made up is on the
/// start's stand-in list.
public struct RealPages: View {
  /// Shown where the app was never started.
  private let unstarted: AnyView
  private let developerPage: @MainActor (any StageHost) -> AnyView
  @State private var host: RealHost?
  @State private var showsHelp = false
  @State private var showsDevelopers = false
  @Environment(\.scenePhase) private var phase

  private let stuck: StuckPage?

  /// What's shown while the app can't read what it needs, and what it calls for "Try again".
  public typealias StuckPage = (_ tryAgain: @escaping () -> Void) -> AnyView

  public init(
    now: @escaping @Sendable () -> Date, unstarted: AnyView, stuck: StuckPage?,
    developerPage: @escaping @MainActor (any StageHost) -> AnyView
  ) {
    self.unstarted = unstarted
    self.developerPage = developerPage
    self.stuck = stuck
    _host = State(initialValue: AppRun.host(clock: now).map { RealHost($0.0, $0.1) })
  }

  private static let features = AllPages.list.adding(NotBuilt.self)

  public var body: some View {
    Group {
      if let host, host.isKnown {
        let windows = PageWindows(runs: true)
        StageView(
          features: Self.features, start: host.first, host: host,
          opened: Binding(get: { host.opened }, set: { host.opened = $0 }), sky: windows.sky
        ) {
          windows.view($0)
        }
        // A control, which may have started the app before these pages were here.
        .onReceive(NotificationCenter.default.publisher(for: WidgetButtons.opening)) { _ in
          if let page = WidgetButtons.takeAsked() { host.opened = page }
        }
        .onAppear { if let page = WidgetButtons.takeAsked() { host.opened = page } }
      } else if host == nil {
        unstarted
      } else if let host, host.isStuck, let stuck {
        stuck { Task { await host.tryAgain() } }
      } else if let host {
        // Not shown as pages, which would take what isn't read yet for none. The way out is here.
        // The launch screen's ground stays, and a normal opening shows nothing else on the way.
        ReadingPage {
          VStack(spacing: 24) {
            ProgressView("Still reading your plan…")
            Button("It’s urgent") {
              Task { _ = await host.carryOut(.send(.lock(.unlock(.urgent)))) }
            }
            Button(SharedWords().callOrTextForHelp.text) { showsHelp = true }
          }
        }
      }
    }
    // A tap on a widget. Heard here, since the tap that starts the app comes before the pages.
    .onOpenURL {
      host?.app.heard(link: $0)
      host?.openAsked()
      Task { await host?.openInvitation() }
    }
    // Outside the group, so that help stays up when the plan is read under it.
    .sheet(isPresented: $showsHelp) {
      if let host {
        StageView(features: Self.features, start: PageID("help"), host: host) {
          PageWindows(runs: true).view($0)
        }
      }
    }
    .sheet(isPresented: $showsDevelopers) {
      if let host { developerPage(host) }
    }
    .task {
      host?.developers.open = { showsDevelopers = true }
      AppRun.pageAsked = { host?.openAsked() }
      await host?.read()
      host?.openAsked()
    }
    // Apps may lock while someone is looking.
    .task(id: phase) {
      while phase == .active, !Task.isCancelled {
        host?.openAfterLock()
        try? await Task.sleep(for: .seconds(5))
      }
    }
    .task {
      guard let health = AppRun.health else { return }
      for await _ in health.changes() { await host?.app.readSleep() }
    }
    .onChange(of: phase) { _, phase in
      if phase == .active {
        Task { await AppRun.parts() }
        host?.diary?.diary.note(.cameToFront)
        Task { await host?.read() }
      }
      if phase == .background {
        host?.diary?.diary.note(.left)
        // What was tapped just before is finished now, and not only at the next opening.
        let app = host?.app
        Task { await BitLonger.during("leaving") { await app?.leave() } }
      }
    }
    // Files can be opened again, so what couldn't be saved is saved now.
    .onReceive(
      NotificationCenter.default.publisher(
        for: UIApplication.protectedDataDidBecomeAvailableNotification)
    ) { _ in Task { await host?.read() } }
  }
}

/// The night's ink on the launch screen's ground, and words only once it has been a while.
private struct ReadingPage<Words: View>: View {
  @ViewBuilder let words: Words
  @State private var showsWords = false

  var body: some View {
    ZStack {
      Colors.launchGround.color.ignoresSafeArea()
      if showsWords { words.foregroundStyle(Colors.text.color) }
    }
    .preferredColorScheme(.dark)
    .task {
      try? await Task.sleep(for: .seconds(Opening.wordsAfter))
      showsWords = !Task.isCancelled
    }
  }
}

@MainActor @Observable private final class RealHost: StageHost {
  let app: AppHost
  let developers: DeveloperKeeper
  let diary = AppRun.diary
  private let still = AppRun.diary.map { StillWatch($0.diary) }
  /// The stage empties it once the page is open.
  var opened: PageID?
  /// Turns over after each step, so that the page is read again.
  private var steps = 0
  var revision: Int { steps }

  init(_ app: AppHost, _ developers: DeveloperKeeper) {
    self.app = app
    self.developers = developers
    app.changed = { [weak self] in self?.steps += 1 }
  }

  var isKnown: Bool {
    _ = steps
    return app.isKnown
  }

  /// Where someone who hasn't finished setup is put back, and otherwise Tonight.
  var first: PageID { Setup.unfinished(app.snapshotForPage()).last ?? .tonight }

  var isStuck: Bool {
    _ = steps
    return app.isStuck
  }

  func tryAgain() async {
    await app.readAgain()
    app.waitAgain()
    steps += 1
    await read()
  }

  /// What's ready first, and then whatever was still being read.
  func read() async {
    await app.refresh()
    steps += 1
    await app.fillIn { [weak self] in self?.steps += 1 }
    for step in Setup.owed(app.snapshotForPage()) + SettingsPart.owed(app.snapshotForPage()) {
      _ = await app.carryOut(step)
    }
    // A link may be what started the app, and it opens before setup too.
    await app.openInvitation()
    // Nothing is opened over a setup that isn't finished.
    if Setup.unfinished(app.snapshotForPage()).isEmpty { app.openWhatIsDue() }
    open()
    steps += 1
  }

  func openInvitation() async {
    await app.openInvitation()
    open()
    steps += 1
  }

  func openAfterLock() {
    guard app.isKnown else { return }
    app.openAfterLock()
    open()
  }

  /// Once the pages are up: before that there's nothing to open it on.
  func openAsked() {
    guard app.isKnown, let page = app.takeLinked() ?? AppRun.takeAsked() else { return }
    opened = page
  }

  func snapshot() -> Snapshot {
    _ = steps
    let snapshot = app.snapshotForPage()
    diary?.diary.look(at: snapshot)
    return snapshot
  }

  func saw(_ moment: StageMoment) { diary?.diary.note(.stage(moment)) }

  func carryOut(_ step: PageStep) async -> PageInput? {
    let answer: PageInput?
    if let diary = diary?.diary {
      answer = await diary.around(
        step, { app.snapshotForPage() }, carry: { await app.carryOut(step) })
    } else {
      answer = await app.carryOut(step)
    }
    open()
    steps += 1
    return answer
  }

  func carryOut(together steps: [PageStep]) async -> [PageInput] {
    let wasKnown = app.isKnown
    let answers: [PageInput]
    if let diary = diary?.diary {
      answers = await diary.around(
        together: steps, { app.snapshotForPage() },
        carry: { await app.carryOut(together: steps) })
    } else {
      answers = await app.carryOut(together: steps)
    }
    open()
    // The stage reads the page itself once its tap is done. Turned over, it would draw it twice.
    if app.isKnown != wasKnown { self.steps += 1 }
    return answers
  }

  private func open() {
    guard let page = app.toOpen else { return }
    app.toOpen = nil
    opened = page
  }

  func dimScreen() {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    scenes.first?.screen.brightness = 0
  }
}
