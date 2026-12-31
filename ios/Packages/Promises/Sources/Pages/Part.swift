import Foundation
import Promises

/// What pages are made of. If a new page seems to need another part, the page is wrong until someone
/// shows why. Every part someone can use has an id, which comes back in a `PageInput`.
public enum Part: Sendable, Equatable {
  /// A small line, one time or number, a small line. `opens` is the id of what a tap sends.
  case bigTime(above: Phrase, value: Phrase, below: Phrase?, locked: Bool, opens: String?)
  case heading(Phrase)
  /// Over the lists of a long page, such as Settings.
  case smallHeading(Phrase)
  case words(Phrase)
  /// 15 points, for a line about the thing above it.
  case note(Phrase)
  /// The only filled card in the app: the line about driving.
  case warning(Phrase, detail: Phrase? = nil, action: PageButton? = nil)
  /// Rows of one group, with a line between them.
  case rows([Row])
  /// `many` allows several answers and shows a checkbox.
  case choices(id: String, [Choice], chosen: Set<String>, many: Bool)
  case card(Card)
  /// One or two, side by side. Times move by 5 minutes.
  case steppers([Stepper])
  case timeBar(TimeBar)
  case chart(Chart)
  case field(id: String, value: String, prompt: Phrase, spoken: Bool, opensTyping: Bool = false)
  case countdown(Phrase, until: Date)
  /// "Undo", until it runs out.
  case undo(id: String, Phrase, until: Date)
  /// iPhone draws the icons and names. The app never learns which they are.
  case appNames(shown: Int, more: Phrase?, of: AppsOf = .night)
  /// Pictures to choose from, each with its name.
  case windows(id: String, [WindowChoice], chosen: WindowID?, showing: WindowShowing = .auto)
  case friendWindows([FriendTile])
  /// Windows as friends see them: one, large, or two side by side.
  /// Touching and holding one does what `hold` says. VoiceOver offers it by that name.
  case framed([FriendWindow], hold: PageButton? = nil)
  /// A window with no frame, large, as it would be shared.
  case preview(WindowID, moves: Bool)
  /// One of a few, in one bar.
  case segments(id: String, [Choice], chosen: String)
  /// A button that belongs to what's above it and not to the page.
  case button(PageButton)
  /// Two that weigh the same, side by side: "Lock now" and "Lock later".
  case pair(PageButton, PageButton)
  /// Today from left to right. Each slice is also a row beside its color.
  case dayBar([DaySlice], from: Phrase, to: Phrase)
  /// A widget, drawn as it will look.
  case widget(Message, wide: Bool)
  /// iPhone's own wheel. The name is what VoiceOver calls it. It stops at the limits.
  case timePicker(id: String, name: Phrase, value: TimeOfDay, within: TimeLimits? = nil)
  /// The same wheel for a day, none before `from`.
  case dayPicker(id: String, name: Phrase, value: Date, from: Date)
  /// The bars that move while the microphone is on, with the word under them.
  case listening(Phrase)
  /// So many dashes, the first `done` of them lit.
  case progress(done: Int, of: Int, spoken: Phrase)
  /// Numbered from 1, each in its own outline.
  case steps([Phrase])
  case bullets([Phrase])
  /// The four shapes of a window's frame, two across. A choice's id is a `WindowLook.Shape`.
  case shapes(id: String, [Choice], chosen: WindowLook.Shape)
  /// The frame's colors, as dots. A tap sends the color's name.
  case frameColors(id: String, [FrameColor], chosen: WindowLook.Frame)
  /// A link as it will look in a message.
  case linkPreview(FriendWindow, title: Phrase, detail: Phrase)
  /// A heading and rows inside one outline.
  case group(Phrase, [Row])
}

public enum WindowShowing: Sendable, Equatable {
  /// A list, or two or three across when each has a price or a note.
  case auto
  /// Three across, with names.
  case grid
  /// Three across, no names on screen. VoiceOver still says them.
  case pictures
  /// Small, in one line that scrolls.
  case strip
  /// Two across, or three of three, whether or not any has a price.
  case tiles
}

/// The earliest and latest a wheel may be left at. The latest may be past midnight.
public struct TimeLimits: Sendable, Equatable {
  public let earliest: TimeOfDay
  public let latest: TimeOfDay

  public init(_ earliest: TimeOfDay, _ latest: TimeOfDay) {
    self.earliest = earliest
    self.latest = latest
  }

  /// The time itself, or the limit nearer to it round the clock.
  public func nearest(_ time: TimeOfDay) -> TimeOfDay {
    func after(_ other: TimeOfDay) -> Int { (other.minutes - earliest.minutes + 1440) % 1440 }
    let span = after(latest)
    let offset = after(time)
    if offset <= span { return time }
    return offset - span < 1440 - offset ? latest : earliest
  }
}

extension Part {
  /// The buttons it's made of, when it's nothing else.
  public var buttons: [PageButton] {
    switch self {
    case .button(let one): [one]
    case .pair(let first, let second): [first, second]
    default: []
    }
  }
}

public struct FrameColor: Sendable, Equatable {
  public let frame: WindowLook.Frame
  /// What VoiceOver calls it.
  public let name: Phrase

  public init(_ frame: WindowLook.Frame, _ name: Phrase) {
    self.frame = frame
    self.name = name
  }
}

public struct Row: Sendable, Equatable, Identifiable {
  public let id: String
  /// On the left, before the name.
  public let time: Phrase?
  public let name: Phrase
  public let detail: Phrase?
  public var end: End
  /// The line that stands out, such as the lock.
  public let strong: Bool
  public let mark: Mark?
  /// A padlock before the name. The name says it in words too.
  public let locked: Bool
  /// A line under its words. With one it's a thing of its own, such as a lock: its name is larger.
  public let below: Below?

  public init(
    _ id: String, time: Phrase? = nil, _ name: Phrase, detail: Phrase? = nil,
    end: End = .opens(nil),
    strong: Bool = false, mark: Mark? = nil, locked: Bool = false, below: Below? = nil
  ) {
    self.locked = locked
    self.below = below
    self.id = id
    self.time = time
    self.name = name
    self.detail = detail
    self.end = end
    self.strong = strong
    self.mark = mark
  }

  public enum Below: Sendable, Equatable {
    /// As many of a lock's icons as there's room for.
    case apps(shown: Int, of: AppsOf = .night)
  }

  /// Before the name.
  public enum Mark: Sendable, Equatable {
    /// It can be dragged to another place. VoiceOver gets "Move up" and "Move down".
    case handle
    /// It stays where it is, among rows that can be dragged: as tall, and its name starts where
    /// theirs do.
    case fixed
    case window(FriendWindow)
    /// The color of a slice in the day bar.
    case slice(DaySlice.Kind)
  }

  public enum End: Sendable, Equatable {
    /// Nothing to tap.
    case nothing(Phrase?)
    /// An arrow, after a value if there is one.
    case opens(Phrase?)
    case toggle(Bool)
    case tick(Bool)
    case apps(shown: Int, more: Phrase?)
    case button(Phrase)
    /// Out of the app: its sign takes the place of the arrow.
    case leaves(Leaves)
  }

  /// A phone, a bubble, an arrow out.
  public enum Leaves: Sendable, Equatable { case calls, texts, opensSite }
}

public struct Choice: Sendable, Equatable, Identifiable {
  public let id: String
  public let name: Phrase
  public let detail: Phrase?

  public init(_ id: String, _ name: Phrase, detail: Phrase? = nil) {
    self.id = id
    self.name = name
    self.detail = detail
  }
}

public struct Card: Sendable, Equatable {
  public let label: Phrase?
  public let title: Phrase
  public let detail: Phrase?
  public let locked: Bool
  /// What a tap sends. Nil for a card that's only read.
  public let opens: String?
  /// How many app icons iPhone draws under the words.
  public let apps: Int
  public let appsOf: AppsOf

  public init(
    label: Phrase? = nil, title: Phrase, detail: Phrase? = nil, locked: Bool = false,
    opens: String? = nil, apps: Int = 0, appsOf: AppsOf = .night
  ) {
    self.apps = apps
    self.appsOf = appsOf
    self.label = label
    self.title = title
    self.detail = detail
    self.locked = locked
    self.opens = opens
  }
}

public struct Stepper: Sendable, Equatable, Identifiable {
  public let id: String
  public let name: Phrase
  public let value: Phrase
  /// What VoiceOver says for each button.
  public let less: Phrase
  public let more: Phrase
  /// False for a time that is shown and can't be changed here.
  public let steps: Bool
  /// False at a limit: that button shows and says it can't go further.
  public let canLess: Bool
  public let canMore: Bool
  /// One short line saying why.
  public let why: Phrase?

  public init(
    _ id: String, _ name: Phrase, _ value: Phrase, less: Phrase, more: Phrase, steps: Bool = true,
    canLess: Bool = true, canMore: Bool = true, why: Phrase? = nil
  ) {
    self.canLess = canLess
    self.canMore = canMore
    self.why = why
    self.id = id
    self.name = name
    self.value = value
    self.less = less
    self.more = more
    self.steps = steps
  }
}

/// Someone's own evening, with a piece of it set aside.
public struct TimeBar: Sendable, Equatable {
  public let from: Date
  public let to: Date
  public let piece: DateInterval
  public let label: Phrase
  public let lock: Date?
  public let marks: [Phrase]

  public init(
    from: Date, to: Date, piece: DateInterval, label: Phrase, lock: Date?, marks: [Phrase]
  ) {
    self.from = from
    self.to = to
    self.piece = piece
    self.label = label
    self.lock = lock
    self.marks = marks
  }
}

/// Times down the side, later is lower. The two series differ in shape as well as color.
public struct Chart: Sendable, Equatable {
  public enum Kind: Sendable, Equatable {
    case dots, nights
    /// Upright, from nothing. `from` is how tall, and a mark with a `value` stands out.
    case bars
  }
  /// What the circles or the squares stand for.
  public struct Series: Sendable, Equatable {
    public let name: Phrase
    /// With an average, the two are drawn apart, each with its line and its value under it.
    public let average: Int?
    public let value: Phrase?

    public init(_ name: Phrase, average: Int? = nil, value: Phrase? = nil) {
      self.name = name
      self.average = average
      self.value = value
    }
  }
  public struct Mark: Sendable, Equatable {
    public let label: Phrase?
    /// Minutes after noon. Nil leaves the place empty.
    public let from: Int?
    /// Set for a bar, from asleep to awake.
    public let to: Int?
    public let second: Bool
    /// Written over a bar.
    public let value: Phrase?

    public init(
      _ label: Phrase?, from: Int?, to: Int? = nil, second: Bool = false, value: Phrase? = nil
    ) {
      self.value = value
      self.label = label
      self.from = from
      self.to = to
      self.second = second
    }
  }
  public let kind: Kind
  public let marks: [Mark]
  public let lines: [Line]
  /// A band to compare with, in minutes after noon.
  public let band: ClosedRange<Int>?
  /// The whole chart in one sentence.
  public let spoken: Phrase
  /// The circles, then the squares.
  public let series: [Series]

  public struct Line: Sendable, Equatable {
    public let at: Int
    public let label: Phrase
    public init(at: Int, _ label: Phrase) {
      self.at = at
      self.label = label
    }
  }

  public init(
    _ kind: Kind, marks: [Mark], lines: [Line], band: ClosedRange<Int>? = nil, spoken: Phrase,
    series: [Series] = []
  ) {
    self.series = series
    self.kind = kind
    self.marks = marks
    self.lines = lines
    self.band = band
    self.spoken = spoken
  }
}

public struct DaySlice: Sendable, Equatable {
  public enum Kind: String, Sendable, CaseIterable { case work, free, other }
  public let kind: Kind
  public let minutes: Int
  /// Written in the slice when it fits.
  public let label: Phrase?

  public init(_ kind: Kind, minutes: Int, label: Phrase? = nil) {
    self.kind = kind
    self.minutes = minutes
    self.label = label
  }
}

public struct WindowChoice: Sendable, Equatable, Identifiable {
  public let id: WindowID
  public let name: Phrase
  public let detail: Phrase?

  public init(_ id: WindowID, _ name: Phrase, detail: Phrase? = nil) {
    self.id = id
    self.name = name
    self.detail = detail
  }
}

public struct FriendTile: Sendable, Equatable, Identifiable {
  public let id: UUID
  public let window: FriendWindow
  public let name: Phrase
  public let detail: Phrase?

  public init(id: UUID, window: FriendWindow, name: Phrase, detail: Phrase?) {
    self.id = id
    self.window = window
    self.name = name
    self.detail = detail
  }
}

/// Whose apps a page draws.
public enum AppsOf: Equatable, Hashable, Sendable {
  /// What the night locks.
  case night
  /// A daytime lock's own, or the night's while it has none.
  case daytime(UUID)
  /// The one app, or the few, a question is about.
  case chosen(AppChoice)
  /// The ones that never lock, or `none` in words where there are none. `version` is the lock's, so
  /// they're read again once others have been chosen.
  case alwaysOpen(none: Phrase, version: Int)
}
