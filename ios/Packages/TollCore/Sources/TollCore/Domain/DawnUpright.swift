import Foundation

/// How the phone stands, as iOS reports it (`UIDeviceOrientation`), for the Dawn screen (#207).
public enum PhoneStand: Sendable, Equatable {
  case portrait, upsideDown
  /// On its side with its top to the left (iOS's `landscapeLeft`), as on a stand.
  case topLeft
  /// On its side with its top to the right (iOS's `landscapeRight`).
  case topRight
  /// Face up, face down, or iOS can't tell: no side is up.
  case flat
}

/// How far the Dawn screen turns its words so they read upright (#207, D123). Dusk is portrait-only,
/// so iOS never turns the screen, and on a stand on its side the words would read sideways. The
/// black and the glow look the same either way, so only the words turn.
public struct DawnUpright: Sendable, Equatable {
  /// Clockwise quarter turns, 0 to 3.
  public let quarterTurns: Int

  public static let portrait = DawnUpright(quarterTurns: 0)

  init(quarterTurns: Int) {
    self.quarterTurns = quarterTurns
  }

  /// Clockwise, as SwiftUI turns a view.
  public var degrees: Double { Double(quarterTurns * 90) }

  /// On its side, the words' room is the screen's height wide and its width tall.
  public var sideways: Bool { quarterTurns % 2 == 1 }

  /// Lying flat, or with no reading, keeps the last stand: a phone tipped back off its stand to be
  /// tapped keeps its words where they were.
  public func next(_ stand: PhoneStand) -> DawnUpright {
    switch stand {
    case .portrait: .portrait
    case .topLeft: DawnUpright(quarterTurns: 1)
    case .upsideDown: DawnUpright(quarterTurns: 2)
    case .topRight: DawnUpright(quarterTurns: 3)
    case .flat: self
    }
  }
}
