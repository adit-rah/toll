import Foundation

// Dawn decodes lossily like everything stored (`Decoding.swift`). A run that can't be read is
// dropped alone, and last night's card says nothing about Dawn rather than something untrue.

extension Dawn {
  enum CodingKeys: String, CodingKey { case on, reminder, run }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      on: c.lossy(.on, or: false), reminder: c.lossy(.reminder, or: false), run: c.lossy(.run))
  }
}

extension DawnRun {
  enum CodingKeys: String, CodingKey { case night, started, stop, stoppedAt }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      night: try c.decode(Date.self, forKey: .night),
      started: try c.decode(Date.self, forKey: .started), stop: c.lossy(.stop),
      stoppedAt: c.lossy(.stoppedAt))
  }
}

extension DawnRun.Stop {
  /// A reason from a newer build reads as the morning's end: last night's card stays quiet.
  public init(from decoder: Decoder) throws { self = try decoder.raw(or: .ended) }
}
