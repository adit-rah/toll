import Foundation

/// How the person says they slept reaches a night record as a correction (D128), as Health's sleep
/// does (D92): the same night appended again one revision up, with the answer under Dusk's own
/// fields, which both model readers ignore. A line is never rewritten, so a changed answer is one
/// more line.
extension NightRecordLine {
  /// The record with the person's answer, one revision up; nil when it doesn't parse or already
  /// holds this answer.
  public static func rated(_ line: Data, _ rating: Int) -> Data? {
    guard var record = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else {
      return nil
    }
    var dusk = record["dusk"] as? [String: Any] ?? [:]
    guard dusk["rating"] as? Int != rating else { return nil }
    dusk["rating"] = rating
    dusk["by"] = Writer.app.rawValue
    record["dusk"] = dusk
    record["record"] = format
    record["rev"] = (record["rev"] as? Int ?? 1) + 1
    return try? JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
  }
}

extension NightLog {
  /// Appends the person's answer for one night. False when the night has no record to answer for,
  /// the answer is outside its levels, or the line couldn't be written.
  @discardableResult
  public func rate(
    _ night: Date, _ rating: Int, calendar: Calendar, config: TollConfig = .defaults
  ) -> Bool {
    guard (1...config.trends.ratingLevels).contains(rating) else { return false }
    let key = NightRecordLine.key(night, calendar: calendar)
    guard let line = current().last(where: { Self.fields($0)?.night == key }) else { return false }
    // The same answer again changes nothing, which is not a failure.
    guard let rated = NightRecordLine.rated(line, rating) else { return true }
    return CoordinatedFile.append(rated + Data([0x0A]), to: url)
  }
}
