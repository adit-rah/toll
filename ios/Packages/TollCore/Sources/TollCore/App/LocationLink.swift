import Foundation

/// Tonight's location note's link (D153). While Using and iOS never asked for Always: "Choose
/// Always", iOS's one prompt, from Dusk. Otherwise, and always while anything is locked, iOS
/// Settings: Always given mid-lock keeps the lock (`Engine.isAtPlace`), but the note doesn't put
/// that change a tap away on a locked screen.
public enum LocationLink: Equatable, Sendable {
  case chooseAlways
  case settings

  public static func choose(whileUsing: Bool, alwaysAsked: Bool, locked: Bool) -> LocationLink {
    whileUsing && !alwaysAsked && !locked ? .chooseAlways : .settings
  }
}
