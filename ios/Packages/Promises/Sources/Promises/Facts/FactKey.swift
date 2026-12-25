import Foundation

/// The name of a fact and the type of its value. A new kind of fact is one `static var` in the file of
/// the part that makes it; nothing here changes.
public struct FactKey<Value: Codable & Sendable & Equatable>: Sendable {
  public let id: String
  public init(_ id: String) { self.id = id }
}

/// Everything known now. Values are kept encoded, so a build that doesn't know a fact carries it along
/// untouched instead of losing it.
public struct Facts: Codable, Sendable, Equatable {
  private var held: [String: Data]

  public init() { held = [:] }

  public subscript<V>(_ key: FactKey<V>) -> Fact<V>? {
    get { held[key.id].flatMap { try? JSONDecoder().decode(Fact<V>.self, from: $0) } }
    set { held[key.id] = newValue.flatMap { try? Self.encoder.encode($0) } }
  }

  /// The value, or nil if it isn't known or has ended.
  public func value<V>(_ key: FactKey<V>, at now: Date) -> V? { self[key]?.value(at: now) }

  /// Every fact's name, for the page that lists them and lets someone delete one.
  public var ids: [String] { held.keys.sorted() }
  public mutating func delete(_ id: String) { held[id] = nil }

  /// The same facts always give the same bytes, so equal means equal.
  private static let encoder: JSONEncoder = {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    return encoder
  }()
}

/// The facts more than one part reads. Anything only one part uses is declared in that part.
extension FactKey where Value == TimeOfDay {
  /// When they usually fall asleep, on the nights before a workday.
  public static var asleep: Self { .init("asleep.weeknight") }
  public static var asleepWeekend: Self { .init("asleep.weekend") }
  public static var awake: Self { .init("awake.weekday") }
  public static var awakeWeekend: Self { .init("awake.weekend") }
}

extension FactKey where Value == Int {
  /// Minutes asleep last night. It ends that evening.
  public static var lastNightMinutes: Self { .init("lastNight.minutes") }
}

extension FactKey where Value == Span {
  /// From falling asleep to waking last night. `lock` is asleep, `unlock` is awake.
  public static var lastNight: Self { .init("lastNight.span") }
}

/// Turns something outside the app into facts. It keeps no raw steps and no calendar titles.
public protocol Sensing: Sendable {
  func facts(at now: Date) async -> Facts
}
