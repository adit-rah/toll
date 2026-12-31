import Foundation

/// The only two ways the light moves so someone can see it: it goes down as apps are locked by hand,
/// and it comes up on the first look in the morning, or when that lock is undone.
public enum Arrival: Sendable, Equatable {
  case set, rise

  /// How long the view takes to where the next page's words let it stand, in seconds.
  public static let landMoves = Tuning.landMoves

  /// One way it goes, and when. A turn that comes before the last one is over goes on from where that
  /// one had it.
  public struct Turn: Sendable, Equatable {
    public let kind: Arrival
    public let began: ContinuousClock.Instant
    let seconds: Double

    public init(_ kind: Arrival, began: ContinuousClock.Instant, seconds: Double) {
      (self.kind, self.began, self.seconds) = (kind, began, seconds)
    }
  }

  /// Between the evening, where all of it is 0, and the night after the lock.
  public struct Frame: Equatable, Sendable {
    /// How far down the light is, to all of it behind the land.
    public var down = 0.0
    /// How near it still is to where it stood as apps were locked: 1 is there, 0 where the page has it.
    public var stays = 1.0
    /// The colors, the land and the air.
    public var night = 0.0
    /// Stars and the moon.
    public var stars = 0.0
    /// The land the words are on. They have their new color from the start, so it's quick.
    public var ground = 0.0
    /// What plays fades off the page's own picture once it's over: the very same one by then.
    public var shows = 1.0
    /// How much of the light shows. It's whole while it moves, and its glow goes behind the land with it.
    public var sheet = 1.0
    public var glow = 1.0

    static let evening = Frame()
    static let night = Frame(down: 1, stays: 0, night: 1, stars: 1, ground: 1)

  }

  /// What every page draws at `now`, whichever page it is and however long it has been there. With
  /// `fades`, for someone who has asked for less motion, the light stays where it is and all of it
  /// fades. `inkTurns` is for words over it that turn from dark to light or back: the sky does so at
  /// once.
  public static func frame(
    of turns: [Turn], at now: ContinuousClock.Instant, fades: Bool, inkTurns: Bool
  ) -> Frame {
    guard let first = turns.first else { return .evening }
    var frame = first.kind == .set ? Frame.evening : .night
    if fades { frame.down = 0 }
    for (place, turn) in turns.enumerated() {
      let next = place + 1 < turns.count ? turns[place + 1].began : now
      let seconds = fades ? Tuning.fadeSeconds : turn.seconds
      let since = (min(next, now) - turn.began) / .seconds(1)
      turn.kind.go(&frame, (since / seconds).clamped(), fades: fades, inkTurns: inkTurns)
      frame.shows = 1 - (since - seconds).ramp(from: 0, to: Tuning.playedFades)
    }
    frame.sheet = fades ? 1 - frame.night : 1
    frame.glow = fades ? 1 - frame.night : max(1 - frame.night, 1 - frame.down)
    return frame
  }

  private func go(_ frame: inout Frame, _ t: Double, fades: Bool, inkTurns: Bool) {
    let from = frame
    let on = { (part: Double, to: Double, share: Double) in part + (to - part) * share }
    let to: Double = self == .set ? 1 : 0
    frame.ground = on(from.ground, to, fades ? t : t.ramp(from: 0, to: 0.05))
    if self == .set { frame.stays = 1 }
    guard !fades else {
      (frame.night, frame.stars) = (on(from.night, to, t), on(from.stars, to, t))
      if self == .rise { frame.stays = on(from.stays, 0, t) }
      return
    }
    switch self {
    // The warm air stays a while after the light has gone, and the stars come last.
    case .set:
      frame.down = on(from.down, 1, t.ramp(from: 0, to: 0.33))
      let night = inkTurns ? t.ramp(from: 0, to: 0.1) : t.ramp(from: 0.4, to: 0.8)
      frame.night = on(from.night, 1, night)
      frame.stars = on(from.stars, 1, t.ramp(from: 0.65, to: 1))
    case .rise:
      let night = t.ramp(from: 0, to: inkTurns ? 0.15 : 0.6)
      (frame.night, frame.stars) = (on(from.night, 0, night), on(from.stars, 0, night))
      let up = t.ramp(from: 0.1, to: 1)
      (frame.down, frame.stays) = (on(from.down, 0, up), on(from.stays, 0, up))
      // Behind the land nobody sees where it stood.
      if from.down == 1 { frame.stays = 0 }
    }
  }
}

/// What's behind the near land, by how it moves: each drawn over the one before.
public struct Depths: Sendable, Equatable {
  public var sky: [Element]
  /// And the moon.
  public var stars: [Element]
  public var light: [Element]
  /// Land the light goes down behind.
  public var far: [Element]

  public init(_ below: [Element]) {
    let isStar = { (element: Element) in element.role == .star || element.role == .moon }
    sky = below.filter { $0.depth == .sky && !isStar($0) }
    stars = below.filter { $0.depth == .sky && isStar($0) }
    light = below.filter { $0.depth == .light }
    far = below.filter { $0.depth == .land }
  }

  /// The sheet of light, without its glow.
  public var sheet: Box? { light.first { $0.role == .light }?.outline.bounds }

  /// How far the light is from where it's drawn. `allGone` is where its top is behind the land, and
  /// `page` where the page it's on has it, if that's elsewhere.
  public func moved(_ frame: Arrival.Frame, allGone: Double, page: Box?) -> Point {
    guard let sheet else { return Point(0, 0) }
    let away = 1 - frame.stays
    let to = page ?? sheet
    let y = (to.y - sheet.y) * away
    let gone = max(0, allGone - sheet.y)
    return Point((to.x - sheet.x) * away, y + (gone - y) * frame.down)
  }
}
