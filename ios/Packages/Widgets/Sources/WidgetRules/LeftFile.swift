import Foundation

/// A file the app or the lock left for a widget. Most saved files hold their value under a version, and
/// the lock writes its answer bare.
public enum LeftFile {
  public static func value<Value: Decodable>(_ type: Value.Type, in data: Data) -> Value? {
    let decoder = JSONDecoder()
    if let held = try? decoder.decode(Held<Value>.self, from: data) { return held.value }
    return try? decoder.decode(Value.self, from: data)
  }

  private struct Held<Value: Decodable>: Decodable {
    let schema: Int
    let value: Value
  }
}
