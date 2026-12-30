import Pages
import Promises

/// A page as the things on it, each with its fields, read from the page's own data, so that three
/// pages can be compared thing by thing and a new kind of part needs nothing here.
typealias Items = [String: [String: String]]

private func fields(_ value: Any) -> [String: String] {
  var found: [String: String] = [:]
  for (n, child) in Mirror(reflecting: value).children.enumerated() {
    // A set prints in any order.
    let value = (child.value as? Set<String>).map { $0.sorted() as Any } ?? child.value
    found[child.label ?? "\(n)"] = String(describing: value)
  }
  return found
}

extension Page {
  /// Keyed by the id a tap sends, where the thing has one. A button may share its id with a row.
  var items: Items {
    var found: Items = [:]
    func add(_ key: String, _ value: [String: String]) {
      var (name, n) = (key, 1)
      while found[name] != nil { (name, n) = ("\(key)#\(n)", n + 1) }
      found[name] = value
    }
    add(
      "words",
      ["title": "\(title as Any)", "lead": "\(lead as Any)", "fine": "\(finePrint as Any)"])
    for button in [corner, main].compactMap({ $0 }) + others {
      add("button \(button.id)", fields(button))
    }
    func rows(_ rows: [Row], in group: String) {
      for (place, row) in rows.enumerated() {
        add(row.id, fields(row).merging(["place": "\(group) \(place)"]) { one, _ in one })
      }
    }
    for part in parts {
      switch part {
      case .rows(let some): rows(some, in: "rows")
      case .group(let title, let some): rows(some, in: "\(title)")
      case .steppers(let some): for one in some { add(one.id, fields(one)) }
      default:
        guard let kind = Mirror(reflecting: part).children.first else { continue }
        let value = fields(kind.value)
        add(value["id"] ?? kind.label ?? "part", value.isEmpty ? ["": "\(kind.value)"] : value)
      }
    }
    return found
  }
}

/// The thing on the page that was touched.
func touched(_ input: PageInput) -> String {
  switch input {
  case .tap(let id), .toggle(let id, _), .move(let id, _), .choose(let id, _), .step(let id, _),
    .time(let id, _), .day(let id, _), .type(let id, _):
    id
  default: ""
  }
}

/// Everything that's on the page between a touch and its answer and shouldn't be.
func between(_ before: Items, _ shown: Items, _ after: Items) -> [(item: String, what: String)] {
  var faults: [(String, String)] = []
  for (key, fields) in shown {
    if before[key] == nil, after[key] == nil {
      faults.append((key, "is shown, and is on neither page"))
      continue
    }
    for (name, value) in fields where before[key]?[name] != value && after[key]?[name] != value {
      let was = before[key]?[name] ?? "not there"
      let will = after[key]?[name] ?? "not there"
      faults.append((key, "\(name): \(was) -> \(value) -> \(will)"))
    }
  }
  for key in before.keys where shown[key] == nil && after[key] != nil {
    faults.append((key, "goes and comes back"))
  }
  return faults.sorted { $0 < $1 }
}
