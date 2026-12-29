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
    return page.startingWith(.note(line))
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
  private let features: FeatureList
  private var flows: [(flow: Flow, pages: [PageID])] = []
  /// The moment last given, for a close that has to open Tonight.
  private var seen: Snapshot

  public init?(_ features: FeatureList, at page: PageID, _ now: Snapshot) {
    self.features = features
    seen = now
    guard let flow = features.flow(at: page, now) else { return nil }
    flows = [(flow, [page])]
    openOver(now)
  }

  public var pageID: PageID { flows.last?.pages.last ?? .tonight }

  /// The tab whose stack this is, so lists inside it slide.
  public var tab: Page.Tab? {
    flows.first?.pages.first.flatMap { Page.Tab(rawValue: $0.rawValue) }
  }

  public func page(_ now: Snapshot) -> Page? {
    flows.last?.flow.page(pageID, now).map { features.withLateNews($0, now) }
  }

  public mutating func tap(_ input: PageInput, _ now: Snapshot) -> [PageStep] {
    seen = now
    guard let top = flows.indices.last else { return [] }
    return flows[top].flow.tap(input, on: pageID, now)
  }

  /// A page of the same flow keeps its state. Another feature's page starts its own, on top. A page
  /// nobody draws changes nothing.
  public mutating func go(_ page: PageID, _ now: Snapshot) {
    seen = now
    // A second tap, or a widget asking for the page already there.
    guard let top = flows.indices.last, page != pageID else { return }
    if flows[top].flow.pages.contains(page) {
      flows[top].pages.append(page)
    } else if let flow = features.flow(at: page, now) {
      flows.append((flow, [page]))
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
    if let flow = features.flow(at: page, now) { flows = [(flow, [page])] }
    openOver(now)
  }

  /// Closing it leads to the tab under it.
  private mutating func openOver(_ now: Snapshot) {
    if tab != nil, let over = page(now)?.over { go(over, now) }
  }
}

extension Page {
  fileprivate func startingWith(_ part: Part) -> Page {
    Page(
      id, layout, wayOut: wayOut, step: step, title: title, lead: lead, corner: corner,
      parts: [part] + parts, main: main, others: others, tab: tab, light: light, picture: picture,
      beside: beside, finePrint: finePrint, everySecond: everySecond, saysItself: saysItself,
      over: over, pinsMain: pinsMain)
  }
}
