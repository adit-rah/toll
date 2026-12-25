import Start

/// The parts that don't exist yet, each with what it waits for. While this list has anything in it, a
/// store build is refused (check-unfinished.sh).
enum StandingIn {
  static let parts: [AppPart] = [
    .lock,  // the lock's side that runs on an iPhone
    .friends,  // no friends part, and the post office has no address
  ]
}
