import Foundation
import Promises

extension Moment {
  /// One answer a week. A yes stands for that week, whatever is tapped after it.
  mutating func heardAwake(_ yes: Bool) {
    guard let review = Review.sunday(at: now, in: calendar) else { return }
    state.unsure.remove(.awake)
    var said = (state.waits.awake ?? []).filter { $0.review != review }
    // A yes from the other question stands: a later "no" can't undo it the same week.
    let already = state.waits.awake?.contains { $0.review == review && $0.yes } ?? false
    said.append(.init(review: review, yes: yes || already))
    state.waits.awake = Array(said.suffix(2))
    if said.count >= 2, said.suffix(2).allSatisfy(\.yes) {
      state.answers.awakeStops = true
      state.moves.wentBack = true
    }
  }
}
