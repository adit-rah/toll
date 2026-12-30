import Pages
import Promises

/// One feature, running, with its state kept out of sight.
struct Flow: Sendable {
  let pages: [PageID]
  var state: any Sendable & Equatable
  private let draw: @Sendable (PageID, any Sendable, Snapshot) -> Page?
  private let handle:
    @Sendable (PageInput, PageID, inout any Sendable & Equatable, Snapshot) -> [PageStep]

  init<F: Feature>(_ feature: F.Type, at page: PageID, _ now: Snapshot) {
    pages = F.pages
    state = F.start(page, now)
    draw = { id, state, now in (state as? F.State).map { F.page(id, $0, now) } }
    handle = { input, id, held, now in
      guard var state = held as? F.State else { return [] }
      let steps = F.tap(input, on: id, &state, now)
      held = state
      return steps
    }
  }

  func page(_ id: PageID, _ now: Snapshot) -> Page? { draw(id, state, now) }

  mutating func tap(_ input: PageInput, on id: PageID, _ now: Snapshot) -> [PageStep] {
    handle(input, id, &state, now)
  }
}

/// Every feature the app has, so a page can be found by its name.
public struct FeatureList: Sendable {
  private let makers: [(pages: [PageID], make: @Sendable (PageID, Snapshot) -> Flow)]

  /// What came too late for the page it was about, so whichever is open says it.
  private let late: @Sendable (Snapshot) -> Phrase?

  public init() { self.init([]) { _ in nil } }

  private init(
    _ makers: [(pages: [PageID], make: @Sendable (PageID, Snapshot) -> Flow)],
    late: @escaping @Sendable (Snapshot) -> Phrase?
  ) {
    self.makers = makers
    self.late = late
  }

  public func sayingLate(_ late: @escaping @Sendable (Snapshot) -> Phrase?) -> FeatureList {
    FeatureList(makers, late: late)
  }

  func withLateNews(_ page: Page, _ now: Snapshot) -> Page {
    guard let line = late(now), page.lead != line, !page.parts.contains(.note(line)) else {
      return page
    }
    var said = page
    said.parts.insert(.note(line), at: 0)
    return said
  }

  public func adding<F: Feature>(_ feature: F.Type) -> FeatureList {
    let make: @Sendable (PageID, Snapshot) -> Flow = { Flow(F.self, at: $0, $1) }
    return FeatureList(makers + [(F.pages, make)], late: late)
  }

  func flow(at page: PageID, _ now: Snapshot) -> Flow? {
    makers.first { $0.pages.contains(page) }?.make(page, now)
  }
}

/// Where someone is: the flows they're in, one opened from another, and the pages of each.
public struct Journey: Sendable {
  private struct Place {
    let page: PageID
    var scrolled = 0.0
  }

  private let features: FeatureList
  private var flows: [(flow: Flow, pages: [Place])] = []
  /// The moment last given, for a close that has to open Tonight.
  private var seen: Snapshot

  public init?(_ features: FeatureList, at page: PageID, _ now: Snapshot) {
    self.features = features
    seen = now
    guard let flow = features.flow(at: page, now) else { return nil }
    flows = [(flow, [Place(page: page)])]
    openOver(now)
  }

  public var pageID: PageID { flows.last?.pages.last?.page ?? .tonight }

  /// How far the page had been scrolled, in points, so that whoever comes back finds it as they left it.
  public var scrolled: Double {
    get { flows.last?.pages.last?.scrolled ?? 0 }
    set {
      guard let top = flows.indices.last, let last = flows[top].pages.indices.last else { return }
      flows[top].pages[last].scrolled = newValue
    }
  }

  /// The lock makes every page into another one, also those under this one, so each opens at its top.
  public mutating func opensAtTheTop() {
    for flow in flows.indices {
      for page in flows[flow].pages.indices { flows[flow].pages[page].scrolled = 0 }
    }
  }

  /// The tab whose stack this is, so lists inside it slide.
  public var tab: Page.Tab? {
    flows.first?.pages.first.flatMap { Page.Tab(rawValue: $0.page.rawValue) }
  }

  public func page(_ now: Snapshot) -> Page? {
    flows.last?.flow.page(pageID, now).map { features.withLateNews($0, now) }
  }

  /// `drawn` is what the page was drawn from, where that's older. Its question is the one that's
  /// answered, also when the plan has another by now. Everything else is as it is now.
  public mutating func tap(
    _ input: PageInput, _ now: Snapshot, drawn: Snapshot? = nil
  ) -> [PageStep] {
    seen = now
    guard let top = flows.indices.last else { return [] }
    var given = now
    if let drawn { given.offer = drawn.offer }
    return flows[top].flow.tap(input, on: pageID, given)
  }

  /// A page of the same flow keeps its state. Another feature's page starts its own, on top. A page
  /// nobody draws changes nothing.
  public mutating func go(_ page: PageID, _ now: Snapshot) {
    seen = now
    // A second tap, or a widget asking for the page already there.
    guard let top = flows.indices.last, page != pageID else { return }
    if flows[top].flow.pages.contains(page) {
      flows[top].pages.append(Place(page: page))
    } else if let flow = features.flow(at: page, now) {
      flows.append((flow, [Place(page: page)]))
    }
  }

  public mutating func back() {
    guard let top = flows.indices.last else { return }
    if flows[top].pages.count > 1 {
      flows[top].pages.removeLast()
    } else {
      close()
    }
  }

  /// The page steps of a tap that follow each other: one turn, however many there are.
  public mutating func follow(_ steps: [PageStep], _ now: Snapshot) {
    for step in steps {
      switch step {
      case .go(let page): go(page, now)
      case .back: back()
      case .close: close()
      case .send, .ask, .chooseApps, .call, .text, .openLink, .share, .fade, .listen,
        .stopListening:
        break
      }
    }
  }

  /// Out of this flow, to where it was opened from. The first flow goes back to its tab, and with
  /// nowhere else to go a close opens Tonight. A way out always leads out.
  public mutating func close() {
    if flows.count > 1 {
      flows.removeLast()
    } else if tab != nil, let root = flows.first, root.pages.count > 1 {
      flows = [(root.flow, [root.pages[0]])]
    } else if tab == nil {
      show(.tonight, seen)
    }
  }

  /// A tab starts its own stack.
  public mutating func show(_ tab: Page.Tab, _ now: Snapshot) {
    let page = PageID(tab.rawValue)
    if let flow = features.flow(at: page, now) { flows = [(flow, [Place(page: page)])] }
    openOver(now)
  }

  /// Closing it leads to the tab under it.
  private mutating func openOver(_ now: Snapshot) {
    if tab != nil, let over = page(now)?.over { go(over, now) }
  }
}
