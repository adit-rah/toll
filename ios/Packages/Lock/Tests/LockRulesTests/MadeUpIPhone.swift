import Foundation
import Promises

@testable import LockDevice
@testable import LockRules

/// The same misbehaving phone, one step further down: the lock's own code for iPhone runs on it. It has
/// files, shields and timers as Apple gives them, and reads a timer's hours by the clock on the wall.
final class MadeUpIPhone: FakePhone {
  var files: [String: Data] = [:]
  /// How often each file was written, also with what it held already. On an iPhone that's a new file too, and
  /// whoever goes by its stamp has to notice.
  private var writes: [String: Int] = [:]
  var shields: [String: AppChoice] = [:]
  private var hours: [String: TimerHours] = [:]
  /// iPhone sometimes answers a program it just woke with an empty list.
  var hidesTimers = false
  var isExtension = false
  /// The widget's file can be neither taken away nor written.
  var keepsAnswer = false

  /// Each call here makes the lock's phone anew. What one look knows lasts as long as the look.
  private var out = PhoneLock.Out()
  var lock: PhoneLock {
    var known = PhoneLock.Known()
    known.phone = id
    known.places = places
    known.tapped = tapped
    known.ticks = ticks
    known.access = isExtension ? nil : access
    return PhoneLock(
      self, saved == .nowhere ? nil : self, in: calendar, known, lastBook: nil, out: out)
  }

  /// Which of two times by that name it takes. Apple doesn't say.
  var meansTheSecond = false

  override func copy() -> FakePhone { MadeUpIPhone(copying: self) }

  override init(_ calendar: Calendar) { super.init(calendar) }
  required init(copying other: FakePhone) {
    super.init(copying: other)
    guard let other = other as? MadeUpIPhone else { return }
    files = other.files
    writes = other.writes
    shields = other.shields
    hours = other.hours
    meansTheSecond = other.meansTheSecond
  }

  // MARK: What tests set and read

  override var calendar: Calendar {
    didSet {
      for (name, hours) in hours { timers[name]?.timer = timer(name, hours) }
    }
  }
  override var saved: Saved {
    didSet {
      switch saved {
      case .earlier: files = [:]
      case .nothing: files[LockFiles.book] = nil
      case .book where oldValue == .newer: setVersion(1)
      case .newer: setVersion(2)
      default: break
      }
    }
  }
  override var data: Data? {
    get {
      (files[LockFiles.book].flatMap { try? JSONSerialization.jsonObject(with: $0) }
        as? [String: Any])?["value"].flatMap {
          try? JSONSerialization.data(withJSONObject: $0, options: .sortedKeys)
        }
    }
    set {
      let value = newValue.flatMap { try? JSONSerialization.jsonObject(with: $0) }
      // What isn't JSON is what's in the file.
      files[LockFiles.book] =
        value.flatMap {
          try? JSONSerialization.data(withJSONObject: ["schema": 1, "value": $0])
        } ?? newValue
    }
  }
  private func setVersion(_ schema: Int) {
    guard let value = data.flatMap({ try? JSONSerialization.jsonObject(with: $0) }) else { return }
    files[LockFiles.book] = try? JSONSerialization.data(
      withJSONObject: ["schema": schema, "value": value])
  }
  override var spare: LockSpare? {
    get { files[LockFiles.spare].flatMap { try? JSONDecoder().decode(LockSpare.self, from: $0) } }
    set { files[LockFiles.spare] = newValue.flatMap { try? JSONEncoder().encode($0) } }
  }
  override var mine: LockBook? {
    get {
      files[LockFiles.beside].flatMap { try? JSONSerialization.jsonObject(with: $0) }
        .flatMap { ($0 as? [String: Any])?["value"] }
        .flatMap { try? JSONSerialization.data(withJSONObject: $0) }
        .flatMap { try? JSONDecoder().decode(LockBook.self, from: $0) }
    }
    set {}
  }
  override var answer: WidgetAnswer? {
    get {
      files[LockFiles.answer].flatMap { try? JSONDecoder().decode(WidgetAnswer.self, from: $0) }
    }
    set {}
  }
  override var hadOne: Bool {
    get { files[LockFiles.spare] != nil }
    set { if newValue, files[LockFiles.spare] == nil { files[LockFiles.spare] = Data() } }
  }
  override var mark: Bool {
    get { files[LockFiles.looking] != nil }
    set { files[LockFiles.looking] = newValue ? Data() : nil }
  }
  override var shield: Shield {
    get { shields.keys.contains { !OldNames.shields.contains($0) } ? .shut : .open }
    set {
      if newValue != .shut { shields = shields.filter { OldNames.shields.contains($0.key) } }
    }
  }
  override var shut: [AppChoice] {
    get {
      (0..<LockNumbers.shields).compactMap { shields[PhoneLock.shield($0)] }
    }
    set {}
  }
  override var oldShut: Bool {
    get { shields.keys.contains { OldNames.shields.contains($0) } }
    set {
      if newValue { shields["block.0"] = AppChoice() } else { shields["block.0"] = nil }
    }
  }

  // MARK: The lock's own code

  override func began(_ wake: LockWake, at now: Date) -> Bool {
    out = PhoneLock.Out()
    self.now = now
    return lock.began(wake, at: now)
  }
  override func ended() { lock.ended() }
  override func read() -> LockRead { lock.read() }
  override func peek() -> LockRead { lock.peek() }
  override func write(_ book: LockBook, spare: LockSpare, beside: Bool) -> Bool {
    lock.write(book, spare: spare, beside: beside)
  }
  override func write(_ spare: LockSpare) { lock.write(spare) }
  override func wayOutBeside() -> String? { lock.wayOutBeside() }
  override func bareWayOut() -> String? { lock.bareWayOut() }
  override func tookBareWayOut() { lock.tookBareWayOut() }
  override func forget() -> Bool { lock.forget() }
  override func setAside() -> String? { lock.setAside() }
  override func putBack(_ aside: String) { lock.putBack(aside) }
  override func asides() -> Swift.Set<Int> { lock.asides() }
  override func removeAside(_ number: Int) { lock.removeAside(number) }
  override func isOldShut() -> Bool { lock.isOldShut() }
  override func removeAnswer() { lock.removeAnswer() }
  override func leave(_ answer: WidgetAnswer) { lock.leave(answer) }
  override func runningTimers() -> [String] { lock.runningTimers() }
  override func start(_ timer: LockTimer) -> Bool { lock.start(timer) }
  override func set(_ apps: [AppChoice]) { lock.set(apps) }
  override func isShut() -> Bool { lock.isShut() }
  override func set(_ apps: [AppChoice], among count: Int) { lock.set(apps, among: count) }
  override func isShut(among count: Int, for book: LockBook) -> Bool {
    lock.isShut(among: count, for: book)
  }
  override func openStrays(from count: Int) { lock.openStrays(from: count) }
  override func liftOld() -> Bool { lock.liftOld() }
  override func reading(for book: LockBook) -> LockReading { lock.reading(for: book) }

  /// What iPhone makes of these hours where the phone is now.
  private func timer(_ name: String, _ hours: TimerHours) -> LockTimer {
    if hours.repeats {
      let from = TimeOfDay(hours.start.hour ?? 0, hours.start.minute ?? 0)
      let to = TimeOfDay(hours.end.hour ?? 0, hours.end.minute ?? 0)
      let length = (to.minutes - from.minutes + 1440) % 1440
      return LockTimer(
        name: name, hours: .daily(from: from, to: to), secondLook: hours.warning.map { length - $0 }
      )
    }
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = calendar.timeZone
    let zone = gregorian.timeZone
    func moment(_ parts: DateComponents) -> Date {
      let first = gregorian.date(from: parts) ?? .distantPast
      guard meansTheSecond, zone.saysTwice(first) else { return first }
      let back = zone.secondsFromGMT(for: first) - zone.secondsFromGMT(for: first + 3 * 3600)
      return first + Double(back)
    }
    let span = Span(lock: moment(hours.start), unlock: moment(hours.end))
    return LockTimer(
      name: name, hours: .once(span),
      secondLook: hours.warning.map { Int(span.seconds / 60) - $0 })
  }
}

extension MadeUpIPhone: ScreenTime {
  func timers() -> [String] { hidesTimers ? [] : Array(timers.keys) }
  func start(_ name: String, _ hours: TimerHours) -> Bool {
    let timer = timer(name, hours)
    let isWrong =
      switch timer.hours {
      case .daily(let from, let to): (to.minutes - from.minutes + 1440) % 1440 < 15
      case .once(let span): span.seconds < 900 || span.seconds > 7 * 86_400 || span.unlock <= now
      }
    if isWrong {
      refusedAsWrong.append("\(timer) at \(now)")
      return false
    }
    guard super.start(timer) else { return false }
    if timers[name] != nil { self.hours[name] = hours }
    return true
  }
  func shut(_ shield: String, _ apps: AppChoice) {
    if isAlive(), access == .allowed { shields[shield] = apps }
  }
  func open(_ shield: String) {
    if shields[shield] != nil, isAlive() { shields[shield] = nil }
  }
  func isShut(_ shield: String) -> Bool { shields[shield] != nil }
  func canRead(_ apps: AppChoice) -> Bool {
    guard apps.data != nil else { return false }
    let book = appsReadable && daytimeAppsGone.isEmpty ? nil : Self.last(files[LockFiles.book])
    // `appsReadable` is about the night's, and a daytime lock can have its own.
    let owners = book?.daytimeChoices.filter { $0.apps == apps }.map(\.id) ?? []
    if owners.isEmpty || book?.nightChoice == apps { return appsReadable }
    return !owners.contains(where: daytimeAppsGone.contains)
  }
  private static func last(_ data: Data?) -> LockBook? {
    struct Written: Decodable { var value: LockBook }
    return data.flatMap { try? JSONDecoder().decode(Written.self, from: $0).value }
  }
}

extension MadeUpIPhone: LockDisk {
  func look(at name: String) -> OnDisk {
    if saved == .unreadable, name == LockFiles.book { return .shut }
    return files[name].map(OnDisk.data) ?? .nothing
  }
  func put(_ data: Data, at name: String) -> Bool {
    guard isAlive(), canWrite, !(keepsAnswer && name == LockFiles.answer) else { return false }
    if ZProbe.isOld, name == LockFiles.book, let old = files[name], ZProbe.sorted(old) == ZProbe.sorted(data) {
      ZProbe.again += 1
      if old == data { ZProbe.equal += 1 }
    }
    files[name] = data
    writes[name, default: 0] += 1
    if name == LockFiles.book, saved != .book { saved = .book }
    return true
  }
  func remove(_ name: String) {
    guard isAlive(), !(keepsAnswer && name == LockFiles.answer) else { return }
    files[name] = nil
    if name == LockFiles.book { saved = .nothing }
  }
  func move(_ name: String, to other: String) -> Bool {
    guard isAlive(), let data = files[name] else { return false }
    files[other] = data
    writes[other, default: 0] += 1
    remove(name)
    // Only one that can't be opened is ever put aside, and moving it doesn't change that.
    if other == LockFiles.book { saved = .unreadable }
    return true
  }
  func hasEarlierLock() -> Bool { saved == .earlier }
  func stamp(of name: String) -> Stamp {
    // A test can also put something there by hand.
    switch look(at: name) {
    case .nothing: .none
    case .shut: .content(.shut)
    case .data(let data) where ZProbe.isOld: .content(.data(ZProbe.isSorted ? ZProbe.sorted(data) : data))
    case .data(let data): .file([writes[name] ?? 0, data.hashValue])
    }
  }
}

enum ZProbe {
  nonisolated(unsafe) static var isOld = false
  nonisolated(unsafe) static var isSorted = false
  nonisolated(unsafe) static var again = 0
  nonisolated(unsafe) static var equal = 0
  static func sorted(_ data: Data) -> Data {
    (try? JSONSerialization.jsonObject(with: data)).flatMap {
      try? JSONSerialization.data(withJSONObject: $0, options: .sortedKeys)
    } ?? data
  }
}
