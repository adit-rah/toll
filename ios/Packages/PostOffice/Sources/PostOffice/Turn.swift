/// One at a time. An actor lets a second call in while the first waits for the network, and two calls
/// about the same box must not pass each other on the way.
enum Lane {
  /// What the server is told about the box.
  case owner
  /// The notes waiting to go.
  case outgoing
}

extension Post {
  func enter(_ lane: Lane) async {
    if taken.insert(lane).inserted { return }
    await withCheckedContinuation { waiting[lane, default: []].append($0) }
  }

  func leaveTurn(_ lane: Lane) {
    if waiting[lane, default: []].isEmpty {
      taken.remove(lane)
    } else {
      waiting[lane]?.removeFirst().resume()
    }
  }
}
