import Foundation
import Promises
import Words

/// A page as the things on it, so three pages can be compared thing by thing.
typealias Items = [String: [String: String]]

private func inWords(_ value: Any?) -> String {
  guard let value else { return "-" }
  return String(describing: value)
}

extension Page {
  var items: Items {
    var found: Items = [:]
    func add(_ key: String, _ attributes: [String: String]) {
      var name = key
      var n = 1
      while found[name] != nil {
        n += 1
        name = "\(key)#\(n)"
      }
      found[name] = attributes
    }
    add("title", ["words": inWords(title?.text)])
    add("lead", ["words": inWords(lead?.text)])
    add("fine", ["words": inWords(finePrint)])
    for button in [corner, main].compactMap({ $0 }) + others {
      add("button \(button.id)", ["words": inWords(button.label.text), "on": "\(button.enabled)"])
    }
    func rows(_ rows: [Row], in part: String) {
      for (place, row) in rows.enumerated() {
        add(
          "row \(row.id)",
          [
            "place": "\(part) \(place)", "time": inWords(row.time?.text), "name": inWords(row.name),
            "detail": inWords(row.detail), "end": inWords(row.end),
          ])
      }
    }
    for part in parts {
      switch part {
      case .rows(let some): rows(some, in: "rows")
      case .group(let title, let some):
        add("group \(inWords(title.text))", [:])
        rows(some, in: "group \(inWords(title.text))")
      case .choices(let id, let some, let chosen, _):
        add("choices \(id)", ["chosen": inWords(chosen.sorted()), "of": inWords(some.map(\.id))])
      case .segments(let id, _, let chosen): add("choices \(id)", ["chosen": chosen])
      case .windows(let id, _, let chosen, _):
        add("choices \(id)", ["chosen": inWords(chosen?.rawValue)])
      case .shapes(let id, _, let chosen): add("choices \(id)", ["chosen": chosen.rawValue])
      case .frameColors(let id, _, let chosen):
        add("choices \(id)", ["chosen": chosen.rawValue])
      case .field(let id, let value, _, _, _): add("field \(id)", ["value": value])
      case .timePicker(let id, _, let value, _): add("time \(id)", ["value": inWords(value)])
      case .dayPicker(let id, _, let value, _): add("day \(id)", ["value": inWords(value)])
      case .steppers(let some):
        for one in some { add("stepper \(one.id)", ["all": inWords(one)]) }
      default:
        let all = inWords(part)
        add("part \(all.prefix { $0 != "(" })", ["all": all])
      }
    }
    return found
  }
}

/// What the person asked this control to show.
func asked(_ input: PageInput) -> (item: String, attribute: String, value: String)? {
  switch input {
  case .time(let id, let time): ("time \(id)", "value", inWords(time))
  case .day(let id, let day): ("day \(id)", "value", inWords(day))
  case .type(let id, let text): ("field \(id)", "value", text)
  default: nil
  }
}

/// The thing on the page that was touched.
func touched(_ input: PageInput) -> String {
  switch input {
  case .tap(let id): "row \(id)"
  case .toggle(let id, _), .move(let id, _): "row \(id)"
  case .choose(let id, _): "choices \(id)"
  case .step(let id, _): "stepper \(id)"
  case .time(let id, _): "time \(id)"
  case .day(let id, _): "day \(id)"
  case .type(let id, _): "field \(id)"
  default: ""
  }
}

/// Everything that's on the page between a touch and its answer and shouldn't be.
func between(_ before: Items, _ shown: Items, _ after: Items) -> [(item: String, what: String)] {
  var faults: [(String, String)] = []
  for (key, attributes) in shown {
    if before[key] == nil, after[key] == nil {
      faults.append((key, "is shown, and is on neither page"))
      continue
    }
    for (name, value) in attributes
    where before[key]?[name] != value && after[key]?[name] != value {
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
