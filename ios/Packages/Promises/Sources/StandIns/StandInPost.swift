import Foundation
import Promises

/// A post office in memory, for several made-up phones.
public actor StandInPostOffice {
  private var boxes: [BoxAddress: (notes: [Kept], passes: Set<WritePass>)] = [:]
  /// `since` is when a held note was handed in.
  private typealias Kept = (note: SealedNote, since: Date?)
  private var made = 0
  private var down = false
  /// Letters written by `StandInLetters`, by the number each sealed note carries.
  private var letters: [UInt32: StandInLetter] = [:]
  private var written: UInt32 = 0
  public init() {}

  /// Makes every call fail, as when the server can't be reached.
  public func goDown(_ down: Bool = true) { self.down = down }
  private func up() throws(PostError) {
    if down { throw .offline }
  }

  func write(_ letter: StandInLetter) -> Data {
    written += 1
    letters[written] = letter
    var bytes = Data(withUnsafeBytes(of: written.bigEndian) { Data($0) })
    bytes.append(Data(count: SealedNote.length - bytes.count))
    return bytes
  }

  func letter(_ note: SealedNote) -> StandInLetter? {
    letters[note.bytes.prefix(4).reduce(0) { $0 << 8 | UInt32($1) }]
  }

  fileprivate func open() throws(PostError) -> BoxAddress {
    try up()
    made += 1
    let box = BoxAddress(number: "\(made)", publicKey: Data([UInt8(made % 256)]))
    boxes[box] = ([], [])
    return box
  }
  fileprivate func leave(
    _ note: SealedNote, in box: BoxAddress, _ pass: WritePass, heldSince since: Date?
  ) throws(PostError) {
    try up()
    guard note.bytes.count == SealedNote.length else { throw .notANote }
    // Like the server: whether it's kept is never said.
    if boxes[box]?.passes.contains(pass) == true { boxes[box]?.notes.append((note, since)) }
  }
  /// As the server does: a held note is given out from the next noon or 6 pm of the box's owner.
  fileprivate func collect(_ box: BoxAddress, at now: Date, _ calendar: Calendar)
    throws(PostError) -> [SealedNote]
  {
    try up()
    guard let kept = boxes[box] else { throw .boxGone }
    let waits = { (note: Kept) in
      guard let since = note.since else { return false }
      let slots = [12, 18].compactMap {
        calendar.nextDate(
          after: since, matching: DateComponents(hour: $0, minute: 0, second: 0),
          matchingPolicy: .nextTime)
      }
      return (slots.min() ?? since) > now
    }
    boxes[box]?.notes = kept.notes.filter(waits)
    return kept.notes.filter { !waits($0) }.map(\.note)
  }
  fileprivate func set(_ pass: WritePass, _ allowed: Bool, in box: BoxAddress) throws(PostError) {
    try up()
    guard boxes[box] != nil else { throw .boxGone }
    if allowed { boxes[box]?.passes.insert(pass) } else { boxes[box]?.passes.remove(pass) }
  }
  fileprivate func close(_ box: BoxAddress) throws(PostError) {
    try up()
    boxes[box] = nil
  }
}

/// One phone's side of it. Like the real one, it asks nothing between midnight and 5:00 am by its
/// clock but to close the box or cancel a pass. The clock is noon on a fixed day unless a test turns it.
public actor StandInPost: PostPart {
  private let office: StandInPostOffice
  private var box: BoxAddress?
  private let now: @Sendable () -> Date
  private let calendar: Calendar

  public init(
    _ office: StandInPostOffice,
    now: @escaping @Sendable () -> Date = { Date(timeIntervalSince1970: 1_800_014_400) },
    calendar: Calendar = StandInPost.utc
  ) {
    self.office = office
    self.now = now
    self.calendar = calendar
  }

  public static let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
  }()

  private func byDay() throws(PostError) {
    if (0..<5).contains(calendar.component(.hour, from: now())) { throw .notNow }
  }

  private func mine() throws(PostError) -> BoxAddress {
    guard let box else { throw .boxGone }
    return box
  }
  public func openBox(deliverTo token: Data?, after waited: ICloudWait) async throws(PostError)
    -> BoxAddress
  {
    if let box { return box }
    try byDay()
    let new = try await office.open()
    box = new
    return new
  }
  public func leave(_ note: SealedNote, in box: BoxAddress, pass: WritePass) async throws(PostError)
  {
    try byDay()
    try await office.leave(note, in: box, pass, heldSince: nil)
  }
  /// A held note may be handed in at any hour.
  func leaveHeld(_ note: SealedNote, in box: BoxAddress, pass: WritePass) async throws(PostError) {
    try await office.leave(note, in: box, pass, heldSince: now())
  }
  public func collect() async throws(PostError) -> [SealedNote] {
    let box = try mine()
    try byDay()
    return try await office.collect(box, at: now(), calendar)
  }
  public func allow(_ pass: WritePass) async throws(PostError) {
    let box = try mine()
    try byDay()
    try await office.set(pass, true, in: box)
  }
  public func refuse(_ pass: WritePass) async throws(PostError) {
    try await office.set(pass, false, in: try mine())
  }
  public func closeBox() async throws(PostError) {
    if let box { try await office.close(box) }
    box = nil
  }
}
