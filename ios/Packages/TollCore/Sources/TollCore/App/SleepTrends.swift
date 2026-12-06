import Foundation

/// Your sleep's measures (#87): when sleep began, how long it lasted, how steady its time is, and
/// how often the phone was reached for after the lock. Each compares the person's first nights with
/// the last judged week (`TrendWeeks`, #165), and says a change only when it is larger than both a
/// floor and their own night to night noise (`TollConfig.Trends`). With too few nights a measure says
/// nothing. Without Health's sleep, Dusk's own nights stand in, named as what they are. Pure and
/// tested.
public struct SleepTrends: Equatable, Sendable {
  public enum Kind: String, Sendable, CaseIterable {
    case asleepBy, timeAsleep, steadiness, reaches
    /// Dusk's own stand-ins when Health has no sleep: the last reach for a locked app, how steady
    /// that is, and the nights the lock ran.
    case phoneDown, phoneSteadiness, nightsLocked
  }

  /// Which way a change went, against the way this measure improves: earlier, longer, steadier,
  /// fewer reaches, more nights locked.
  public enum Way: Equatable, Sendable {
    case toward, away, steady
  }

  public struct Change: Equatable, Sendable {
    public var way: Way
    public var line: String
    /// The judged week against the first nights, in the measure's own units.
    public var by: Double
  }

  /// A range of values on the chart; a line when `low == high`.
  public struct Band: Equatable, Sendable {
    public var low: Double
    public var high: Double
  }

  /// The last `chartNights` nights, oldest first, with the first nights' level and the last
  /// week's drawn across it.
  public struct Chart: Equatable, Sendable {
    public enum Style: Equatable, Sendable {
      /// A time each night; earlier is drawn higher, as a day reads down.
      case times
      case bars
    }

    public var style: Style
    public var values: [Double?]
    public var first: Band?
    public var recent: Band?
    /// How many of the last columns the recent band spans.
    public var recentColumns: Int
    /// The nights of the first and last columns, for the opened measure's axis.
    public var from: Date?
    public var to: Date?
  }

  public struct Measure: Equatable, Sendable, Identifiable {
    public var kind: Kind
    /// "11:20 pm", "7 h 35 m", "± 20 min", "1.4", "6 of 7".
    public var value: String
    /// What the value is: "Average, last 7 nights".
    public var detail: String
    /// Nil until there are first nights and enough recent ones to compare.
    public var change: Change?
    /// Dusk's counts beside it: "Locked 6 of the last 7 nights", "2 pauses in the last 7 nights".
    public var context: String?
    public var chart: Chart
    public var spoken: String
    public var id: Kind { kind }
    /// Opened (D130): what the measure is and how to read its chart, the nights it spans, and
    /// its highest and lowest night where that means something.
    public var about: String { Copy.Trends.about(kind) }
    public var legend: String? {
      chart.first != nil ? Copy.Trends.legendBoth : chart.recent != nil ? Copy.Trends.legend : nil
    }
    public var span: String?
    public var range: String?

    /// A stand-in from Dusk's own nights, not measured sleep.
    public var standIn: Bool { [.phoneDown, .phoneSteadiness, .nightsLocked].contains(kind) }
  }

  /// What the section says about where its numbers come from.
  public enum Source: Equatable, Sendable {
    /// Health's sleep.
    case health
    /// Health was chosen and has no recent sleep: a watch adds it.
    case healthEmpty
    /// Health wasn't chosen: Dusk's own nights, and a way to add Health.
    case dusk
  }

  public var measures: [Measure]
  public var source: Source

  public init(
    nights past: [PastNight], health: Bool, now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) {
    let rules = config.trends
    let reader = Reader(
      past: past, anchor: calendar.startOfDay(for: now.addingTimeInterval(-12 * 3600)),
      calendar: calendar, rules: rules, weekday: config.unlocks.refillWeekday)
    let onsets = reader.series { night in
      night.slept.map { reader.minutesFromNoon($0.onset, night: night.night) }
    }
    let recentSleep = onsets.filter { reader.isRecent($0.night) }.count
    source = recentSleep >= rules.minShow ? .health : health ? .healthEmpty : .dusk
    var measures: [Measure] = []
    if source == .health {
      let asleep = reader.series { $0.slept.map { Double($0.minutes) } }
      measures += [
        reader.mean(.asleepBy, onsets, lowerIsBetter: true, floor: rules.floorMinutes),
        reader.mean(.timeAsleep, asleep, lowerIsBetter: false, floor: rules.floorMinutes),
        reader.spread(.steadiness, onsets),
      ].compactMap { $0 }
    } else {
      let reach = reader.series { night in
        night.ran ? night.lastReach.map { reader.minutesFromNoon($0, night: night.night) } : nil
      }
      measures += [
        reader.mean(.phoneDown, reach, lowerIsBetter: true, floor: rules.floorMinutes),
        reader.nightsLocked(),
        reader.spread(.phoneSteadiness, reach),
      ].compactMap { $0 }
    }
    let reaches = reader.series { night in
      night.ran ? (night.reaches ?? night.taps?.count).map(Double.init) : nil
    }
    if var measure = reader.mean(
      .reaches, reaches, lowerIsBetter: true, floor: rules.floorReaches)
    {
      measure.context = reader.pausesLine()
      measures.append(measure)
    }
    if source == .health, let first = measures.firstIndex(where: { $0.kind == .asleepBy }) {
      measures[first].context = reader.lockedLine()
    }
    self.measures = measures.map { reader.opened($0) }
  }

  public var isEmpty: Bool { measures.isEmpty }
}

/// A value for each night that has one, oldest first.
typealias NightSeries = [(night: Date, value: Double)]

/// Reads the measures from the nights: which are recent, the first nights, and each comparison.
struct Reader {
  let past: [PastNight]
  /// Last night's key in the morning, tonight's in the evening: the recent nights end here.
  let anchor: Date
  let calendar: Calendar
  let rules: TollConfig.Trends
  /// The day a week starts on (D99's, the pauses' refill day): the trend lines are judged then.
  let weekday: Int

  func series(_ value: (PastNight) -> Double?) -> NightSeries {
    past.compactMap { night in value(night).map { (night.night, $0) } }
  }

  func minutesFromNoon(_ date: Date, night: Date) -> Double {
    let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: night) ?? night
    return date.timeIntervalSince(noon) / 60
  }

  func isRecent(_ night: Date, nights: Int? = nil) -> Bool {
    let back = (nights ?? rules.recentNights) - 1
    guard let from = calendar.date(byAdding: .day, value: -back, to: anchor) else { return false }
    return night >= from && night <= anchor
  }

  /// A measure that's an average a night: falling asleep, the minutes asleep, reaches. The value is
  /// the last week's trimmed mean; the change is the judged week's.
  func mean(_ kind: SleepTrends.Kind, _ series: NightSeries, lowerIsBetter: Bool, floor: Double)
    -> SleepTrends.Measure?
  {
    let recent = series.filter { isRecent($0.night) }
    guard recent.count >= rules.minShow else { return nil }
    let now = Stats.trimmed(recent.map(\.value), rules.trim)
    let (found, then) = looks(series, floor: floor, lowerIsBetter: lowerIsBetter)
    let look = inForce(found)
    let firstLevel = look.map { _ in Stats.trimmed(then, rules.trim) }
    let change = look.map { look in
      SleepTrends.Change(
        way: look.way, line: Copy.Trends.change(kind, by: look.d, way: look.way, first: then.count),
        by: look.d)
    }
    let value = Copy.Trends.value(kind, now, calendar: calendar, anchor: anchor)
    let detail = Copy.Trends.detail(kind, nights: recent.count)
    return SleepTrends.Measure(
      kind: kind, value: value, detail: detail, change: change,
      chart: chart(
        series, style: kind == .reaches || kind == .timeAsleep ? .bars : .times,
        first: firstLevel.map { .init(low: $0, high: $0) }, recent: .init(low: now, high: now)),
      spoken: Copy.Trends.spoken(kind, value: value, detail: detail, change: change?.line))
  }

  /// How steady a time is: the trimmed mean distance of each night from the middle of the days
  /// around it, over two weeks, compared on those distances (a robust Brown–Forsythe test).
  func spread(_ kind: SleepTrends.Kind, _ series: NightSeries) -> SleepTrends.Measure? {
    let recent = series.filter { isRecent($0.night, nights: rules.steadyNights) }
    guard recent.count >= rules.minSteady else { return nil }
    let now = Stats.trimmed(deviations(recent.sorted { $0.night < $1.night }), rules.trim)
    let middle = Stats.median(recent.map(\.value))
    let (found, then) = looks(
      series, floor: rules.floorSteady, lowerIsBetter: true, steady: true)
    let look = inForce(found)
    let firstSpread = Stats.trimmed(then, rules.trim)
    let firstMiddle = Stats.median(
      series.sorted { $0.night < $1.night }.prefix(rules.steadyNights).map(\.value))
    let firstBand = look.map { _ in
      SleepTrends.Band(low: firstMiddle - firstSpread, high: firstMiddle + firstSpread)
    }
    let change = look.map { look in
      SleepTrends.Change(
        way: look.way,
        line: Copy.Trends.steadyChange(from: firstSpread, way: look.way, first: then.count),
        by: look.d)
    }
    let value = Copy.Trends.spread(now)
    let detail = Copy.Trends.detail(kind, nights: recent.count)
    return SleepTrends.Measure(
      kind: kind, value: value, detail: detail, change: change,
      chart: chart(
        series, style: .times, first: firstBand,
        recent: .init(low: middle - now, high: middle + now), columns: rules.steadyNights),
      spoken: Copy.Trends.spoken(kind, value: value, detail: detail, change: change?.line))
  }

  /// The nights the lock ran, of the last seven, against the first seven: counts, not a sample, so
  /// only the floor applies. Judged on the same week as the others.
  func nightsLocked() -> SleepTrends.Measure? {
    let series = series { $0.ran ? 1 : 0 }.sorted { $0.night < $1.night }
    let recent = series.filter { isRecent($0.night) }
    guard recent.count >= rules.minShow else { return nil }
    let ran = Int(recent.map(\.value).reduce(0, +))
    let first = Array(series.prefix(rules.baselineNights))
    let judged = monday(of: anchor)
    let from = day(-7, from: judged)
    let later = series.filter {
      $0.night >= from && $0.night < judged && $0.night > (first.last?.night ?? .distantFuture)
    }
    var change: SleepTrends.Change?
    if first.count == rules.baselineNights, later.count >= rules.minRecent {
      // Out of seven either way, so a week with six nights recorded compares too.
      let d =
        (Stats.mean(later.map(\.value)) - Stats.mean(first.map(\.value)))
        * Double(rules.baselineNights)
      let way: SleepTrends.Way =
        abs(d) < rules.floorNights ? .steady : d > 0 ? .toward : .away
      change = .init(
        way: way, line: Copy.Trends.change(.nightsLocked, by: d, way: way, first: first.count),
        by: d)
    }
    let value = Copy.Trends.of(ran, recent.count)
    let detail = Copy.Trends.detail(.nightsLocked, nights: recent.count)
    return SleepTrends.Measure(
      kind: .nightsLocked, value: value, detail: detail, change: change,
      chart: chart(series, style: .bars, first: nil, recent: nil),
      spoken: Copy.Trends.spoken(.nightsLocked, value: value, detail: detail, change: change?.line))
  }

  /// "Locked 6 of the last 7 nights": what Dusk did, beside the sleep it's for.
  func lockedLine() -> String? {
    let recent = past.filter { isRecent($0.night) }
    guard !recent.isEmpty else { return nil }
    return Copy.Trends.locked(recent.filter(\.ran).count, of: recent.count)
  }

  /// "2 pauses in the last 7 nights", from records that kept them.
  func pausesLine() -> String? {
    let nights = past.filter { isRecent($0.night) }
    let recent = nights.filter(\.ran).compactMap(\.pauses)
    guard !recent.isEmpty else { return nil }
    return Copy.Trends.pauses(recent.reduce(0, +), nights: nights.count)
  }

  func chart(
    _ series: NightSeries, style: SleepTrends.Chart.Style, first: SleepTrends.Band?,
    recent: SleepTrends.Band?, columns: Int? = nil
  ) -> SleepTrends.Chart {
    let count = rules.chartNights
    let byNight = Dictionary(series.map { ($0.night, $0.value) }, uniquingKeysWith: { a, _ in a })
    let all: [Double?] = (0..<count).map { column in
      calendar.date(byAdding: .day, value: column - count + 1, to: anchor).flatMap { byNight[$0] }
    }
    // The chart starts at the first night it has: in someone's first week, columns for nights
    // before they began left the drawing pushed into the card's right half.
    let values = Array(all.drop { $0 == nil })
    let from = calendar.date(byAdding: .day, value: 1 - values.count, to: anchor)
    return SleepTrends.Chart(
      style: style, values: values, first: first, recent: recent,
      recentColumns: min(values.count, columns ?? rules.recentNights),
      from: values.isEmpty ? nil : from, to: values.isEmpty ? nil : anchor)
  }
}
