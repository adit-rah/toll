import Foundation
import Promises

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
  /// Under it, at most two. A page for someone awake at night has no main button, and up to four
  /// quiet ones.
  public let others: [PageButton]
  /// `main` and the first of the others share a line: "Add free time", "End free time".
  public let beside: Bool
  /// A small line read before the title of a view: what was chosen that led here.
  public let above: Phrase?
  /// `main` stays at the bottom even at the largest text, where words above would push it off,
  /// and over a list of ticks before all of it is in sight.
  public let pinsMain: Bool
  /// A few small words under the buttons.
  public let finePrint: Phrase?
  /// Drawn again each second, for a page whose words count down.
  public let everySecond: Bool
  public let tab: Tab?
  public let light: Light
  /// Which window the picture is. Nil is the person's own, as it looks now.
  public let picture: Picture?
  /// Whether the light is in its sky, and where.
  public let skyLight: SkyLight
  /// How far the evening has gone here: 0 at its start, 1 just before the lock. The sky and the
  /// ground are those of that hour. Nil is the hour it is.
  public let evening: Double?
  /// VoiceOver says its title and first words as soon as a tap leads here, for a page that says
  /// something went wrong.
  public let saysItself: Bool
  /// A page that opens over this tab each time the tab is shown, until this is nil again.
  public let over: PageID?
  /// The pages it's one of, which follow each other.
  public var flow: Flow?

  public init(
    _ id: PageID, _ layout: Layout, wayOut: WayOut? = nil, step: Phrase? = nil,
    title: Phrase? = nil,
    lead: Phrase? = nil, corner: PageButton? = nil, parts: [Part] = [], main: PageButton? = nil,
    others: [PageButton] = [], tab: Tab? = nil, light: Light = .usual,
    picture: Picture? = nil, beside: Bool = false, finePrint: Phrase? = nil,
    everySecond: Bool = false, saysItself: Bool = false, over: PageID? = nil,
    pinsMain: Bool = false, above: Phrase? = nil,
    skyLight: SkyLight? = nil, evening: Double? = nil, flow: Flow? = nil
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
    self.above = above
    self.finePrint = finePrint
    self.everySecond = everySecond
    self.tab = tab
    self.light = light
    self.picture = picture
    self.saysItself = saysItself
    self.over = over
    self.skyLight = skyLight ?? (layout == .home ? .byTheClock : .absent)
    self.evening = evening
    self.flow = flow
  }

  /// Pages someone goes through one after another. Their titles stand at one height and the view stays
  /// still behind them, so only the words change.
  public enum Flow: Sendable, Equatable, CaseIterable {
    case setup
    /// The week, on Sunday.
    case review
    /// Something has changed.
    case change
    /// How sleep works.
    case learning
    /// Adding the widget.
    case widget
  }

  public enum Layout: Sendable, Equatable {
    /// The one screen that changes with the time: Tonight.
    case home
    /// One question, one answer or one moment. The view stands on the land, and the land holds the
    /// title, the words and the buttons.
    case view
    /// For reading, and for choosing from a list. Only the air of the hour, no view.
    case list
  }

  public enum SkyLight: Sendable, Equatable {
    case absent
    /// Where the clock puts it on its way down. Tonight only.
    case byTheClock
    /// Clear of the skyline: its foot is so many of its own heights above it.
    case standing(Double)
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
    /// "I can't sleep": the colors after the lock at any hour, and no clock.
    case awakeAtNight
    /// Notes for a doctor, because they get printed.
    case paper
  }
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
    /// A real answer beside the main one: a quiet block.
    case quiet
    /// Skips, leaves or explains: words only.
    case words
    /// Can't be brought back.
    case delete
  }
}
