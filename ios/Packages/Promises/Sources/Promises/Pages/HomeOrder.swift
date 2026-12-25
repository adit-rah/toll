/// The home screen's parts, in the order someone wants them.
public struct HomeOrder: Codable, Sendable, Equatable {
  public enum Part: String, Codable, Sendable, CaseIterable {
    case lastNight, thisWeek, test, tasks, daytimeLock
  }
  public var order: [Part]
  public var hidden: Set<Part>

  public init(order: [Part] = Part.allCases, hidden: Set<Part> = [.daytimeLock]) {
    self.order = order
    self.hidden = hidden
  }

  enum CodingKeys: String, CodingKey { case order, hidden }

  /// A part from a newer version is left out, and one this file has never heard of comes last.
  public init(from decoder: any Decoder) throws {
    let box = try decoder.container(keyedBy: CodingKeys.self)
    func read(_ key: CodingKeys) -> [Part] {
      (try? box.decodeIfPresent([String].self, forKey: key) ?? [])?.compactMap(Part.init) ?? []
    }
    var seen: Set<Part> = []
    order = (read(.order) + Part.allCases).filter { seen.insert($0).inserted }
    hidden = Set(read(.hidden))
  }

  public func encode(to encoder: any Encoder) throws {
    var box = encoder.container(keyedBy: CodingKeys.self)
    try box.encode(order.map(\.rawValue), forKey: .order)
    try box.encode(hidden.map(\.rawValue).sorted(), forKey: .hidden)
  }
}

extension OwnKey where Value == HomeOrder {
  public static var homeOrder: Self { .init("settings.home") }
}
