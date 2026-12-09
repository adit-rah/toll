import Foundation

/// What the person's sleep model says, as the app reads it (TollData's `ModelStore`) and hands it
/// over: plain numbers, so the rules and the words that use them never link the model (#189).
public struct ModelReading: Equatable, Sendable {
  /// The one thing the model may tell someone (D66): how falling asleep compared in weeks the lock
  /// started earlier. Said as "in weeks when", never "because" (D138).
  public struct Insight: Equatable, Sendable {
    /// Minutes sooner asleep with the lock `earlier` minutes before the person's own start;
    /// negative is later.
    public var minutes: Double
    /// The range the model shows (90%), in the same sense. It never crosses zero: the zero test
    /// that lets the insight show is stricter.
    public var low: Double
    public var high: Double
    /// The usable nights it rests on.
    public var nights: Int
    /// How much earlier the compared start is (`start_30_earlier`).
    public var earlier: Int

    public init(minutes: Double, low: Double, high: Double, nights: Int, earlier: Int = 30) {
      self.minutes = minutes
      self.low = low
      self.high = high
      self.nights = nights
      self.earlier = earlier
    }

    public var sooner: Bool { minutes > 0 }

    /// The side a settled start sits on (D66): earlier when an earlier start meant sooner asleep.
    func supports(_ offset: Int) -> Bool { sooner ? offset < 0 : offset > 0 }
  }

  /// Usable nights so far.
  public var nights: Int
  /// While the model shows one; never before 28 usable nights (D113).
  public var insight: Insight?

  public init(nights: Int, insight: Insight? = nil) {
    self.nights = nights
    self.insight = insight
  }
}

extension YourSleep {
  /// The insight on Your sleep (#189, D138): the way, then the sentence with the weeks compared and
  /// the model's range, then where the sleep came from. A finding, never a grade (D104) or a cause:
  /// the start is drawn a week at a time, and a few weeks can each hold an exam or a trip.
  public struct Finding: Equatable, Sendable {
    public var sooner: Bool
    /// "Asleep sooner": the way, with no number, so no one figure stands in for the range.
    public var value: String
    /// "In weeks when apps locked 30 min earlier, you fell asleep 5 to 19 min sooner."
    public var line: String
    /// "From 34 nights of sleep in Apple Health".
    public var detail: String
    public var spoken: String

    init(_ insight: ModelReading.Insight) {
      sooner = insight.sooner
      // In the insight's own sense, so the range reads smaller end first either way.
      let sign = insight.sooner ? 1.0 : -1.0
      let ends = [insight.low * sign, insight.high * sign].map(Self.whole).sorted()
      value = Copy.Timing.foundValue(sooner: sooner)
      line = Copy.Timing.foundLine(
        sooner: sooner, earlier: insight.earlier, low: ends[0], high: ends[1])
      detail = Copy.Timing.foundDetail(nights: insight.nights)
      spoken = Copy.Timing.foundSpoken(
        sooner: sooner, earlier: insight.earlier, low: ends[0], high: ends[1],
        nights: insight.nights)
    }

    /// Whole minutes, at least 1: the range never reaches zero, so "0" would say less than it is.
    static func whole(_ minutes: Double) -> Int { max(1, Int(minutes.rounded())) }
  }

  /// The insight when the model shows one; otherwise, with personal timing on, the line that says
  /// Dusk is still learning, or past `enough` nights that nothing clear showed. Nothing for someone
  /// who never chose timing.
  static func finding(_ model: ModelReading?, timingOn: Bool, enough: Int) -> (Finding?, String?) {
    if let insight = model?.insight { return (Finding(insight), nil) }
    return (nil, timingOn ? Copy.Timing.learning(nights: model?.nights, enough: enough) : nil)
  }
}
