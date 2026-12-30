import Foundation

/// A screen, written as data. One stage draws every page and does all the moving, so a page never
/// names a color, a font, a size or a movement, and it can be tested without an iPhone.
public struct Page: Sendable, Equatable, Identifiable {
  public let id: PageID
  public let layout: Layout
  public let wayOut: WayOut?
  /// "3 of 8", beside the way out.
  public var step: Phrase?
  public let title: Phrase?
  public let lead: Phrase?
  /// One small button beside the title, such as "Invite".
  public let corner: PageButton?
  public var parts: [Part]
  /// The one filled button.
  public let main: PageButton?
  /// Under it, at most two. A page for someone awake at night has no filled button, and up to four
  /// outlines.
  public let others: [PageButton]
  /// `main` and the first outline share a line: "Add free time", "End free time".
  public let beside: Bool
  /// `main` stays at the bottom even at the largest text, where words above would push it off.
  public let pinsMain: Bool
  /// A few small words under the buttons.
  public let finePrint: Phrase?
  /// Drawn again each second, for a page whose words count down.
  public let everySecond: Bool
  public let tab: Tab?
  public let light: Light
  /// Which window the picture is. Nil is the person's own, as it looks now.
  public let picture: Picture?
  /// VoiceOver says its title and first words as soon as a tap leads here, for a page that says
  /// something went wrong.
  public let saysItself: Bool
  /// A page that opens over this tab each time the tab is shown, until this is nil again.
  public let over: PageID?

  public init(
    _ id: PageID, _ layout: Layout, wayOut: WayOut? = nil, step: Phrase? = nil,
    title: Phrase? = nil,
    lead: Phrase? = nil, corner: PageButton? = nil, parts: [Part] = [], main: PageButton? = nil,
    others: [PageButton] = [], tab: Tab? = nil, light: Light = .usual,
    picture: Picture? = nil, beside: Bool = false, finePrint: Phrase? = nil,
    everySecond: Bool = false, saysItself: Bool = false, over: PageID? = nil, pinsMain: Bool = false
  ) {
    self.id = id
    self.layout = layout
    self.wayOut = wayOut
    self.step = step
    self.title = title
    self.lead = lead
    self.corner = corner
    self.parts = parts
    self.main = main
    self.others = others
    self.beside = beside
    self.pinsMain = pinsMain
    self.finePrint = finePrint
    self.everySecond = everySecond
    self.tab = tab
    self.light = light
    self.picture = picture
    self.saysItself = saysItself
    self.over = over
  }

  public enum Layout: Sendable, Equatable {
    /// Lists, charts and forms. No picture.
    case list
    /// A question or a choice, under the picture.
    case above
    /// A moment: a result, the lock. The picture fills the screen.
    case whole
    /// The one screen that changes with the time.
    case home
  }

  public enum Picture: Sendable, Equatable {
    /// Any window at an hour of the day, such as one in the shop.
    case window(WindowID, at: TimeOfDay)
    /// A view as a picture or a film of it shows it.
    case shared(WindowID)
    case friend(FriendWindow)
  }

  /// Back inside a flow, Close at its start.
  public enum WayOut: Sendable, Equatable {
    case back, close
    /// A tap on anything that isn't a button closes, and these words at the bottom say so.
    case anywhere(Phrase)
  }

  public enum Tab: String, Sendable, CaseIterable { case tonight, sleep, friends, settings }

  public enum Light: Sendable, Equatable {
    /// The clock and the lock choose.
    case usual
    /// "I can't sleep": nearly black, amber words, no filled button.
    case awakeAtNight
    /// Notes for a doctor, because they get printed.
    case paper
  }
}

/// A page's name. Each part of the app declares its own, in an extension beside the page.
public struct PageID: RawRepresentable, Hashable, Codable, Sendable {
  public let rawValue: String
  public init(rawValue: String) { self.rawValue = rawValue }
  public init(_ name: String) { rawValue = name }

  // The four tabs.
  public static let tonight = PageID("tonight")
  public static let sleep = PageID("sleep")
  public static let friends = PageID("friends")
  public static let settings = PageID("settings")
}

public struct PageButton: Sendable, Equatable, Identifiable {
  public let id: String
  public let label: Phrase
  public let kind: Kind
  public let enabled: Bool
  /// Drawn before the label.
  public let symbol: Symbol?

  public enum Symbol: Sendable, Equatable { case microphone }

  public init(
    _ id: String, _ label: Phrase, _ kind: Kind = .words, enabled: Bool = true,
    symbol: Symbol? = nil
  ) {
    self.symbol = symbol
    self.id = id
    self.label = label
    self.kind = kind
    self.enabled = enabled
  }

  public enum Kind: Sendable, Equatable {
    case main
    /// A real answer: an outline.
    case outline
    /// Skips, leaves or explains: words only.
    case words
    /// Underlined words at the page's edge, such as "Where this comes from".
    case link
    /// Can't be brought back.
    case delete
  }
}
