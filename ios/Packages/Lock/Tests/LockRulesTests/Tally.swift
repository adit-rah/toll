extension MadeUpLife {
  struct Tally {
    var lives = 0
    var nights = 0
    var locked = 0
    var unlocks = 0
    var sameOne = 0
    var looks = 0
    var stopped = 0
    var refused = 0
    var most = 0
    /// Answers given before every timer was set.
    var unfinished = 0
    /// Evenings with plans that were judged.
    var plans = 0

    mutating func add(_ other: Tally) {
      lives += other.lives
      nights += other.nights
      locked += other.locked
      unlocks += other.unlocks
      sameOne += other.sameOne
      looks += other.looks
      stopped += other.stopped
      refused += other.refused
      plans += other.plans
      unfinished += other.unfinished
      most = max(most, other.most)
    }
  }
}
