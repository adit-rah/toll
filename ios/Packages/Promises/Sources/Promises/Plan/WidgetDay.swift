import Foundation

/// What the app leaves for its widget of the plan: what comes at what time over the next days, and
/// nothing of why. The widget opens no plan's file, where the health answers are. It's removed before
/// every change and written after, as `WidgetAnswer` is. With none, or one that's run out, the widget
/// shows the window alone.
public struct WidgetDay: Codable, Sendable, Equatable {
  public static let form = 1
  public static let name = "widget-day.json"
  public static let file = "kept/" + name
  /// How many nights it holds, the one that's on included.
  public static let nights = 7

  public struct Line: Codable, Sendable, Equatable {
    public let line: PlanLineKind
    public let at: Date
    public let ends: Date?

    public init(line: PlanLineKind, at: Date, ends: Date? = nil) {
      self.line = line
      self.at = at
      self.ends = ends
    }
  }

  /// A later lock the plan asks about, for one night.
  public struct LateEvent: Codable, Sendable, Equatable {
    public let offer: PlanOffer.ID
    public let lock: Date
    public let ends: Date

    public init(offer: PlanOffer.ID, lock: Date, ends: Date) {
      self.offer = offer
      self.lock = lock
      self.ends = ends
    }
  }

  public let form: Int
  public let from: Date
  public let until: Date
  public let zone: String
  public var days: [Day]
  public var lateEvent: LateEvent?
  /// The night on which they've said they went outside.
  public let wentOutside: Night?
  /// While a friend's "Go to bed" may come with a button that locks early. The app works it out by
  /// the rule its own pages use, and says nothing of why. Nil means no button.
  public let friendMayLock: DateInterval?
  /// The lock's usual times, and the person's window and city, as the app has them.
  /// Whether someone awake may be told to get up, by the rule the app's page uses. It follows from
  /// their health answer, so it's only a yes or no, and the file says it's about health. Nil is no.
  public var mayGetUp: Bool?
  public var slept: Slept?
  /// The night whose tasks for tomorrow are written.
  public var tasksWritten: Night?
  /// The habit a test asks for tonight, and its time where it has one.
  public var test: Test?
  /// Whether "Go outside" reads "Open the curtains". Nil is from before it was written.
  public var opensCurtains: Bool?
  public let usual: UsualHours?
  public let window: WindowID
  public let sky: SkyPlace

  /// How long the last night was, and the night the day it's told on belongs to.
  public struct Slept: Codable, Sendable, Equatable {
    public var night: Night
    public var minutes: Int

    public init(night: Night, minutes: Int) {
      self.night = night
      self.minutes = minutes
    }
  }

  public struct Test: Codable, Sendable, Equatable {
    /// Told on the calendar day it was written, morning and evening alike.
    public var on: Date
    public var habit: String
    public var at: Date?

    public init(on: Date, habit: String, at: Date? = nil) {
      self.on = on
      self.habit = habit
      self.at = at
    }
  }

  public struct Day: Codable, Sendable, Equatable {
    public let night: Night
    public let lines: [Line]

    public init(night: Night, lines: [Line]) {
      self.night = night
      self.lines = lines
    }
  }

  public init(
    _ plan: some PlanPart, at now: Date, calendar: Calendar, usual: UsualHours?, window: WindowID,
    sky: SkyPlace, wentOutside: Night? = nil, friendMayLock: DateInterval? = nil,
    mayGetUp: Bool? = nil, slept: Slept? = nil, tasksWritten: Night? = nil, test: Test? = nil
  ) {
    let first = Night(containing: now, in: calendar)
    form = Self.form
    from = now
    zone = calendar.timeZone.identifier
    until = first.adding(Self.nights, in: calendar).date(at: TimeOfDay(12, 0), in: calendar) ?? now
    days = (0..<Self.nights).compactMap { offset in
      plan.tonight(first.adding(offset, in: calendar)).map { tonight in
        Day(
          night: tonight.night,
          lines: tonight.lines.map { Line(line: $0.line.kind, at: $0.at, ends: $0.ends) })
      }
    }
    let offered = plan.offer(at: now)
    if let offered, case .lateEvent(let lock) = offered.change {
      lateEvent = LateEvent(offer: offered.id, lock: lock, ends: offered.ends)
    } else {
      lateEvent = nil
    }
    self.wentOutside = wentOutside
    self.friendMayLock = friendMayLock
    self.mayGetUp = mayGetUp
    self.slept = slept
    self.tasksWritten = tasksWritten
    self.test = test
    opensCurtains = plan.opensCurtains()
    self.usual = usual
    self.window = window
    self.sky = sky
  }

  /// Whether a widget drawn from it would be the same. When it was written doesn't count.
  public func shows(sameAs other: WidgetDay) -> Bool {
    form == other.form && zone == other.zone && until == other.until && days == other.days
      && lateEvent == other.lateEvent && wentOutside == other.wentOutside && usual == other.usual
      && window == other.window && sky == other.sky && friendMayLock == other.friendMayLock
      && mayGetUp == other.mayGetUp && slept == other.slept && tasksWritten == other.tasksWritten
      && test == other.test && opensCurtains == other.opensCurtains
  }

  /// Whether it can still be believed at this moment.
  public func holds(at now: Date, in calendar: Calendar) -> Bool {
    form == Self.form && zone == calendar.timeZone.identifier && from <= now && now < until
  }
}
