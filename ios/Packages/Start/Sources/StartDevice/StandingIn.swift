import Start

/// The parts that don't exist yet, each with what it waits for. While this list has anything in it, a
/// store build is refused (check-unfinished.sh).
enum StandingIn {
  static let parts: [AppPart] = [
    .friends,  // no friends part, and the post office has no address
    .windows,  // no part keeps the chosen window or sells one, and no page's own settings are saved
    .evening,  // no part keeps tasks, free time or naps
    .questions,  // only notifications and alarms are asked for, and nothing is shared
    .sky,  // the sky is one city's until places are read
  ]
}

extension AppPart {
  /// For the developers' page.
  public static var standingIn: [AppPart] { StandingIn.parts }
}
