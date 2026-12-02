import Foundation

/// Testing only, removed before launch with the activity log: each time buying or restoring didn't
/// finish, and StoreKit's words for why, so a tester can read what the App Store said. Written by
/// the app alone, and it never leaves the phone (spec §9).
public struct StoreLog: Sendable {
  public let url: URL

  /// The latest few are enough to read why the last tries failed.
  public static let maxLines = 20

  public init(url: URL = AppGroup.file("store.jsonl")) {
    self.url = url
  }

  public func append(_ note: StoreNote) {
    guard var line = try? DuskStore.encoder.encode(note) else { return }
    line.append(0x0A)
    CoordinatedFile.update(url) { data in
      let kept = (data ?? Data()).split(separator: 0x0A).suffix(Self.maxLines - 1)
      return kept.reduce(into: Data()) { $0 += $1 + [0x0A] } + line
    }
  }

  /// Newest first; a line that can't be read is skipped.
  public func read() -> [StoreNote] {
    let decoder = DuskStore.decoder
    return (CoordinatedFile.read(url) ?? Data()).split(separator: 0x0A)
      .compactMap { try? decoder.decode(StoreNote.self, from: Data($0)) }
      .reversed()
  }
}

/// Written lossily (docs/architecture.md): a stage a newer build added reads as a purchase problem,
/// and only the time is required.
extension StoreNote: Codable {
  enum CodingKeys: String, CodingKey {
    case at, stage, detail
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    at = try container.decode(Date.self, forKey: .at)
    problem = StoreProblem(
      stage: container.lossy(.stage, or: .purchase), detail: container.lossy(.detail))
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(at, forKey: .at)
    try container.encode(problem.stage, forKey: .stage)
    try container.encodeIfPresent(problem.detail, forKey: .detail)
  }
}
