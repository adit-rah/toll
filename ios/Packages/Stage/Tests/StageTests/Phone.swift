#if os(macOS)
  import AppKit
  import Pages
  import Promises
  import StageRules
  import StandIns
  import SwiftUI
  import Testing

  @testable import Stage

  extension PageID {
    static let list = PageID("list")
    static let question = PageID("question")
    static let other = PageID("other")
    /// A tap anywhere on it closes it.
    static let closes = PageID("closes")
    var hasView: Bool { self != .list && self != .settings }
  }

  enum Four: Feature {
    static let pages: [PageID] = [.tonight, .settings, .list, .question, .other, .closes]
    static func start(_ page: PageID, _ now: Snapshot) -> Int { 0 }
    static func page(_ id: PageID, _ state: Int, _ now: Snapshot) -> Page {
      let words = Phrase(id.rawValue)
      return switch id {
      case .tonight: Page(id, .home, title: words, parts: [.words(words)], tab: .tonight)
      case .settings: Page(id, .list, title: words, parts: [.words(words)], tab: .settings)
      case .list: Page(id, .list, wayOut: .back, title: words, parts: [.words(words)])
      case .other: Page(id, .view, wayOut: .back, title: words, skyLight: .byTheClock)
      case .closes: Page(id, .view, wayOut: .anywhere(words), title: words)
      // With a light of its own, or its view would be Tonight's.
      default: Page(id, .view, wayOut: .back, title: words, skyLight: .standing(0.8))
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
    var text = DynamicTypeSize.large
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

    /// What it looks like when it's the first page opened.
    func whole() async throws -> Drawing {
      let fresh = Phone(at: stage?.pageID ?? opened, moment, lessMotion: lessMotion, paint: paint)
      fresh.now.text = text
      defer { fresh.close() }
      return try await fresh.still()
    }
  }

  extension StageView {
    /// Nothing is under way that it knows of.
    fileprivate var isStill: Bool {
      !arriving && shown.goes == nil && !draggingBack && playing == nil && shown.coming == nil
        && shown.sheets.count == 1
        && caughtUp == host.revision
    }
  }

  /// Each test draws some phones, and more than a few of them at once hold each other up.
  @MainActor enum Turns {
    private static var taken = 0

    static func take() async {
      while taken >= 4 { try? await Task.sleep(for: .milliseconds(50)) }
      taken += 1
    }

    static func give() { taken -= 1 }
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
    let window: NSWindow
    let view: NSView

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

    /// The page once nothing is on its way any more: the stage says so, and it looks the same for longer
    /// than anything that moves stands still.
    func still() async throws -> Drawing {
      let ends = ContinuousClock.now + .seconds(90)
      var (last, times): (Drawing?, Int) = (nil, 0)
      while ContinuousClock.now < ends {
        try await Task.sleep(for: .milliseconds(120))
        guard now.stage?.isStill == true else {
          (last, times) = (nil, 0)
          continue
        }
        let new = try drawn()
        times = new == last ? times + 1 : 0
        last = new
        if times == 3 { return new }
      }
      throw NeverStill(page: now.stage?.pageID)
    }

    struct NeverStill: Error { let page: PageID? }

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
    /// What it does each time it's drawn, for a window that takes long.
    var draws: (@MainActor () -> Void)?
    var body: some View {
      if let draws {
        Canvas { context, size in
          draws()
          context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(color))
        }
      } else {
        color
      }
    }
  }

  private struct Screen: View {
    @Bindable var now: Now
    let start: PageID

    var body: some View {
      stage.environment(\.scenePhase, now.phase).dynamicTypeSize(now.text)
    }

    private var stage: some View {
      var stage = StageView(
        features: FeatureList().adding(Four.self), start: start, host: now, opened: $now.asked
      ) { now.paint($0) }
      stage.lessMotion = now.lessMotion
      stage.isDrawn = { now.stage = $0 }
      return stage
    }
  }

  struct Drawing: Equatable {
    private(set) var colors: [SIMD3<Double>] = []
    let wide: Int

    /// One point in every four, each way, whether the screen has one pixel to a point or two.
    init?(_ image: NSBitmapImageRep, every points: Int = 4) {
      let (width, height) = (image.pixelsWide, image.pixelsHigh)
      let step = points * width / Int(image.size.width)
      guard step > 1, let space = CGColorSpace(name: CGColorSpace.sRGB), let whole = image.cgImage,
        let context = CGContext(
          data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
          space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
      else { return nil }
      context.draw(whole, in: CGRect(x: 0, y: 0, width: width, height: height))
      guard let data = context.data else { return nil }
      let bytes = data.bindMemory(to: UInt8.self, capacity: width * height * 4)
      wide = stride(from: step / 2, to: width, by: step).underestimatedCount
      for y in stride(from: step / 2, to: height, by: step) {
        for x in stride(from: step / 2, to: width, by: step) {
          let at = (y * width + x) * 4
          let color = SIMD3(Double(bytes[at]), Double(bytes[at + 1]), Double(bytes[at + 2]))
          colors.append(color / 255)
        }
      }
    }

    /// Whether most of it is red.
    var showsView: Bool {
      colors.count { $0.x > $0.y + 0.2 && $0.x > $0.z + 0.2 } * 2 > colors.count
    }

    /// Whether there's nothing on it but the one color.
    var isEmpty: Bool {
      guard let first = colors.first else { return true }
      return colors.allSatisfy {
        let apart = $0 - first
        return max(abs(apart.x), abs(apart.y), abs(apart.z)) < 0.03
      }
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
