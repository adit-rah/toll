#if os(macOS)
  import AppKit
  import Pages
  import Promises
  import StageRules
  import StandIns
  import SwiftUI
  import Testing

  @testable import Stage

  /// A page that stands looks as it does when it's the first one opened, whatever came before it: its
  /// whole view, and once. Every view but the first lay under the color of the ground, and no rule could
  /// see it, so here the stage is drawn.
  @MainActor @Suite(.serialized) struct AtRestTests {
    enum Step: Sendable {
      case open(PageID)
      case night, evening
      case lessMotion(Bool)
      /// How long until the next one: long enough to be there, or on its way still.
      static let waits: [Double] = [0.02, 0.1, 0.25, 0.8]
    }

    nonisolated static let less: [Step] = [.lessMotion(true)]
    nonisolated static let rows: [[Step]] = [
      // A page for reading and back, a question and back, and one question after another.
      [.open(.list), .open(.tonight)],
      [.open(.question), .open(.tonight)],
      [.open(.question), .open(.other), .open(.list), .open(.other)],
      [.open(.list), .open(.settings), .open(.question)],
      // The lock, its undoing, and both on a page that isn't Tonight.
      [.night], [.night, .evening], [.open(.question), .night, .evening, .open(.tonight)],
      // Someone changes the setting on the way.
      [.open(.question), .lessMotion(true), .open(.tonight), .lessMotion(false), .open(.other)],
      [.night, .lessMotion(true), .evening, .open(.list), .lessMotion(false), .open(.tonight)],
    ]

    @Test(arguments: rows.indices, [false, true])
    func aPageAtRestIsTheWholePage(row: Int, lessMotion: Bool) async throws {
      let steps = (lessMotion ? Self.less : []) + Self.rows[row]
      // All at once, since most of it is waiting.
      let phones = Step.waits.map { (wait: $0, phone: Phone()) }
      try await Phone.rest()
      let taken = phones.map { wait, phone in
        Task {
          for step in steps {
            phone.take(step)
            try? await Task.sleep(for: .seconds(wait))
          }
        }
      }
      for one in taken { await one.value }
      let last = try #require(phones.first).phone.now
      let fresh = Phone(at: last.opened, last.moment, lessMotion: last.lessMotion)
      try await Phone.rest()
      let whole = try fresh.drawn()
      #expect(whole.showsView == last.opened.hasView)
      for (wait, phone) in phones {
        let differs = try phone.drawn().differs(from: whole)
        #expect(differs < 0.002, "row \(row), a step each \(wait) s, less motion \(lessMotion)")
      }
    }
  }

  extension PageID {
    fileprivate static let list = PageID("list")
    static let question = PageID("question")
    fileprivate static let other = PageID("other")
    fileprivate var hasView: Bool { self != .list && self != .settings }
  }

  enum Four: Feature {
    static let pages: [PageID] = [.tonight, .settings, .list, .question, .other]
    static func start(_ page: PageID, _ now: Snapshot) -> Int { 0 }
    static func page(_ id: PageID, _ state: Int, _ now: Snapshot) -> Page {
      let words = Phrase(id.rawValue)
      return switch id {
      case .tonight: Page(id, .home, title: words, parts: [.words(words)], tab: .tonight)
      case .settings: Page(id, .list, title: words, parts: [.words(words)], tab: .settings)
      case .list: Page(id, .list, wayOut: .back, title: words, parts: [.words(words)])
      case .other: Page(id, .view, wayOut: .back, title: words, skyLight: .byTheClock)
      default: Page(id, .view, wayOut: .back, title: words)
      }
    }
    static func tap(_ input: PageInput, on page: PageID, _ state: inout Int, _ now: Snapshot)
      -> [PageStep]
    { [] }
  }

  @MainActor @Observable final class Now: StageHost {
    var asked: PageID?
    var opened: PageID
    var moment: Snapshot
    var lessMotion: Bool
    var revision = 0
    /// Whether the app is in front.
    var phase = ScenePhase.active
    /// The stage as it's drawn, for a finger to take hold of.
    @ObservationIgnored var stage: StageView<Red>?
    /// What a view is painted with, for a test that tells them apart.
    @ObservationIgnored var paint: (StageBackdrop) -> Red = { _ in Red() }
    /// How often the screen was made as dim as it goes.
    private(set) var dimmed = 0

    init(_ opened: PageID, _ moment: Snapshot, _ lessMotion: Bool) {
      (self.opened, self.moment, self.lessMotion) = (opened, moment, lessMotion)
    }

    func snapshot() -> Snapshot { moment }
    func carryOut(_ step: PageStep) async -> PageInput? { nil }
    func dimScreen() { dimmed += 1 }
  }

  /// The stage in a window of its own, with a red view that lets half of what's under it through: none,
  /// one and two are three colors.
  @MainActor final class Phone {
    static let evening = Snapshot.standIn(at: TimeOfDay(21, 0))
    /// Locked by hand just now, so the light goes down, and up again for the evening.
    static let night: Snapshot = {
      var now = evening
      // At the same time it would be the same look, and nothing is drawn for that.
      now.now += 1
      now.lock = LockStatus(
        .locked(Locked(since: now.now, early: true, undoUntil: now.now + 10)),
        span: now.lock.span.map { Span(lock: now.now, unlock: $0.unlock) }, apps: 3,
        unlocksLeft: nil, version: 1)
      return now
    }()

    let now: Now
    private let window: NSWindow
    private let view: NSView

    init(
      at page: PageID = .tonight, _ moment: Snapshot = Phone.evening, lessMotion: Bool = false,
      paint: ((StageBackdrop) -> Red)? = nil
    ) {
      _ = NSApplication.shared
      now = Now(page, moment, lessMotion)
      if let paint { now.paint = paint }
      let frame = CGRect(x: 0, y: 0, width: 393, height: 852)
      view = NSHostingView(rootView: Screen(now: now, start: page))
      view.frame = frame
      window = NSWindow(
        contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
      window.isReleasedWhenClosed = false
      window.contentView = view
      window.orderFrontRegardless()
    }

    isolated deinit { window.close() }

    /// Kept until here, so that nothing takes it away while it's looked at.
    func close() { window.orderOut(nil) }

    func take(_ step: AtRestTests.Step) {
      switch step {
      case .open(let page): (now.asked, now.opened) = (page, page)
      case .night: turns(to: Self.night)
      case .evening: turns(to: Self.evening)
      case .lessMotion(let less): now.lessMotion = less
      }
    }

    func turns(to moment: Snapshot) {
      now.moment = moment
      now.revision += 1
    }

    /// Longer than any page takes to come, and than a page waits before it reads the host again.
    static func rest() async throws { try await Task.sleep(for: .seconds(1.5)) }

    func drawn() throws -> Drawing { try #require(Drawing(picture())) }

    func picture() throws -> NSBitmapImageRep {
      let image = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
      view.cacheDisplay(in: view.bounds, to: image)
      return image
    }

    /// Every picture it can take for this long, each with its time.
    func film(_ seconds: Double) async throws -> [(at: Double, NSBitmapImageRep)] {
      let clock = ContinuousClock()
      let began = clock.now
      var film: [(at: Double, NSBitmapImageRep)] = []
      while clock.now - began < .seconds(seconds) {
        film.append(((clock.now - began) / .seconds(1), try picture()))
        try await Task.sleep(for: .milliseconds(4))
      }
      return film
    }
  }

  struct Red: View {
    var color = Color.red.opacity(0.5)
    var body: some View { color }
  }

  private struct Screen: View {
    @Bindable var now: Now
    let start: PageID

    var body: some View { stage.environment(\.scenePhase, now.phase) }

    private var stage: some View {
      var stage = StageView(
        features: FeatureList().adding(Four.self), start: start, host: now, opened: $now.asked
      ) { now.paint($0) }
      stage.lessMotion = now.lessMotion
      stage.isDrawn = { now.stage = $0 }
      return stage
    }
  }

  struct Drawing {
    private(set) var colors: [SIMD3<Double>] = []
    let wide: Int

    /// One pixel in every eight, each way.
    init?(_ image: NSBitmapImageRep, every: Int = 8) {
      wide = stride(from: 4, to: image.pixelsWide, by: every).underestimatedCount
      for y in stride(from: 4, to: image.pixelsHigh, by: every) {
        for x in stride(from: 4, to: image.pixelsWide, by: every) {
          guard let color = image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return nil }
          colors.append([color.redComponent, color.greenComponent, color.blueComponent])
        }
      }
    }

    /// Whether most of it is red.
    var showsView: Bool {
      colors.count { $0.x > $0.y + 0.2 && $0.x > $0.z + 0.2 } * 2 > colors.count
    }

    /// Whether it's as dark as it goes, but for the one line on it.
    var isBlack: Bool { colors.count { $0.max() < 0.06 } * 20 > colors.count * 19 }

    /// Where the other has another color, to say so when a test fails.
    func apart(from other: Drawing) -> String {
      zip(colors, other.colors).enumerated().filter { _, two in
        let apart = two.0 - two.1
        return max(abs(apart.x), abs(apart.y), abs(apart.z)) > 0.03
      }.prefix(30).map { at, two in
        "\(at % wide),\(at / wide): \(two.0.shown) for \(two.1.shown)"
      }.joined(separator: "; ")
    }

    /// The share of it that has another color.
    func differs(from other: Drawing) -> Double {
      guard colors.count == other.colors.count else { return 1 }
      let differ = zip(colors, other.colors).count { one, two in
        let apart = one - two
        return max(abs(apart.x), abs(apart.y), abs(apart.z)) > 0.03
      }
      return Double(differ) / Double(colors.count)
    }
  }

  extension SIMD3<Double> {
    fileprivate var shown: String {
      [x, y, z].map { String(Int(($0 * 100).rounded())) }.joined(separator: "/")
    }
  }
#endif
