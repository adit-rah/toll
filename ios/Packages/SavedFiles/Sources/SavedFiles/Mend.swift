import Foundation

/// Reads what can't be read whole, by leaving out the smallest thing that's in the way: a field its
/// type can do without, or else the entry it's in. Whoever writes next keeps the file as it was.
struct Mend {
  /// A value nobody has filled in, as JSON. A field that has to be there and isn't is taken from it.
  var new: JSONText?

  /// `lost` says which fields something went missing from, such as "answers.coffee" or "records". Nil
  /// when nothing can be read, or so much is broken that it's another shape and not damage.
  func read<Value: Decodable>(_ type: Value.Type, from data: Data) -> (
    value: Value, lost: Set<String>
  )? {
    var text = JSONText(data)
    var lost: Set<String> = []
    for _ in 0...Numbers.mostLeftOut {
      do {
        return (try JSONDecoder().decode(type, from: Data(text.bytes)), lost)
      } catch DecodingError.keyNotFound(let key, let at) {
        if let value = new?.value(at: at.codingPath + [key]),
          text.put(value, named: key, in: at.codingPath)
        {
          continue
        }
        guard let place = text.cut(at.codingPath) else { return nil }
        lost.insert(Self.name(place))
      } catch DecodingError.typeMismatch(_, let at), DecodingError.valueNotFound(_, let at),
        DecodingError.dataCorrupted(let at)
      {
        guard let place = text.cut(at.codingPath) else { return nil }
        lost.insert(Self.name(place))
      } catch {
        return nil
      }
    }
    return nil
  }

  /// As far as the first list: which entry it was says nothing to anyone.
  private static func name(_ place: [any CodingKey]) -> String {
    place.prefix { $0.intValue == nil }.map(\.stringValue).joined(separator: ".")
  }
}
