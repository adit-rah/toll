import Start

/// The parts that don't exist yet, each with what it waits for. While this list has anything in it, a
/// store build is refused (check-unfinished.sh).
enum StandingIn {
  static let parts: [AppPart] = []
}

extension AppPart {
  /// For the developers' page.
  public static var standingIn: [AppPart] { StandingIn.parts }
}
