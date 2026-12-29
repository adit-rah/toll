import Foundation
import Promises

struct StandInLetter: Sendable {
  let id: String
  let sender: Data
  let day: Int
  let content: NoteContent
  let order: UInt64
}

/// `LettersPart` for one made-up phone, with nothing sealed: the notes go through `StandInPostOffice`.
/// It keeps the rules the real one keeps, so the friends part can be built and tested against it.
public actor StandInLetters: LettersPart {
  private let office: StandInPostOffice
  private let post: StandInPost
  private let now: @Sendable () -> Date
  private let calendar: Calendar
  private var box: BoxAddress?
  /// Passes to allow or cancel that the server hasn't heard of yet, in order.
  private var untold: [(pass: WritePass, allowed: Bool)] = []
  private var queued:
    [(
      id: String, note: SealedNote, box: BoxAddress, pass: WritePass, by: Date, mayWait: Bool,
      isAnswer: Bool, again: Bool, isWritten: Bool
    )] =
      []
  private var unread: [Received] = []
  private var seen: Set<String> = []
  /// Written by someone whose answer isn't in yet, to be looked at again.
  private var tooEarly: [SealedNote] = []
  private var passes: Set<WritePass> = []
  /// Links waiting for an answer: each one's secret, and its pass.
  private var invitations: [String: WritePass] = [:]
  private var answered: [String: Data] = [:]
  private var failing: Date?
  private var due: [String: Date] = [:]
  private var made = 0

  public init(
    _ office: StandInPostOffice,
    now: @escaping @Sendable () -> Date = { Date(timeIntervalSince1970: 1_800_014_400) },
    calendar: Calendar = StandInPost.utc
  ) {
    self.office = office
    self.post = StandInPost(office, now: now, calendar: calendar)
    self.now = now
    self.calendar = calendar
  }

  private var byDay: Bool { !(0..<5).contains(calendar.component(.hour, from: now())) }
  private var today: Int { Int(now().timeIntervalSince1970 / 86400) }

  private var cancelled: Set<WritePass> = []
  private var abouts: [WritePass: Data] = [:]

  public func keysAreHere() async -> Bool { box != nil }

  public func friendsHere() async throws(PostError) -> FriendsHere {
    box == nil ? .notFound : .here
  }

  public func deliverAlerts(to token: Data) async throws(PostError) {}

  public func isCancelled(_ pass: WritePass) async throws(PostError) -> Bool {
    cancelled.contains(pass)
  }

  public func openBox(deliverTo token: Data?, after waited: ICloudWait) async throws(PostError)
    -> BoxAddress
  {
    let box = try await post.openBox(deliverTo: token, after: waited)
    self.box = box
    return box
  }

  public func closeBox() async throws(PostError) {
    queued = []
    unread = []
    untold = []
    box = nil
    failing = nil
    passes = []
    invitations = [:]
    abouts = [:]
    cancelled = []
    try await post.closeBox()
  }

  public func deliverWidgets(to token: Data) async throws(PostError) {}

  public func invite(look: WindowLook, timeZone: String?) async throws(PostError)
    -> Invitation
  {
    guard let box else { throw .boxGone }
    guard invitations.count < 20 else { throw .tooMany }
    made += 1
    let pass = WritePass(secret: "\(box.number).pass.\(made)")
    let answer = "\(box.number).answer.\(made)"
    do { try await allow(pass) } catch {
      untold.removeAll { $0.pass == pass }
      passes.remove(pass)
      throw error
    }
    invitations[answer] = pass
    return Invitation(
      look: look, box: box, pass: pass, timeZone: timeZone, answer: answer)
  }

  public func allow(_ pass: WritePass) async throws(PostError) {
    guard box != nil else { throw .boxGone }
    // Cancelled once, never good again.
    guard !cancelled.contains(pass) else { return }
    guard passes.contains(pass) || passes.count < 40 else { throw .tooMany }
    passes.insert(pass)
    untold.append((pass, true))
    try await tell()
  }

  public func refuse(_ pass: WritePass) async throws(PostError) {
    // A person's removal ends every link still waiting.
    try await cancel(pass, andLinks: !invitations.values.contains(pass))
  }

  public func end(_ pass: WritePass) async throws(PostError) {
    try await cancel(pass, andLinks: false)
  }

  public func remember(_ about: Data, for pass: WritePass) async throws(PostError) {
    guard box != nil else { throw .boxGone }
    guard about.count <= 4096 else { throw .notANote }
    guard !cancelled.contains(pass) else { return }
    guard passes.contains(pass) else { throw .refused }
    abouts[pass] = about
  }

  public func remembered() async throws(PostError) -> [Data] { Array(abouts.values) }

  public func dropWaiting(to box: BoxAddress) async throws(PostError) {
    queued.removeAll { $0.box.number == box.number }
    if queued.isEmpty { failing = nil }
  }

  private func cancel(_ pass: WritePass, andLinks: Bool) async throws(PostError) {
    guard box != nil else { throw .boxGone }
    var gone = [pass]
    if andLinks { gone += invitations.values }
    for pass in gone {
      passes.remove(pass)
      abouts[pass] = nil
      cancelled.insert(pass)
      untold.removeAll { $0.pass == pass }
    }
    invitations = invitations.filter { !gone.contains($0.value) }
    // Ahead of anything waiting for the morning: a removal goes at any hour.
    untold = gone.map { ($0, false) } + untold
    do { try await tell() } catch .notNow {}
  }

  private func tell() async throws(PostError) {
    while let next = untold.first {
      if next.allowed {
        try await post.allow(next.pass)
      } else {
        try await post.refuse(next.pass)
      }
      untold.removeFirst()
    }
  }

  public func send(
    _ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date
  ) async throws(PostError) -> LetterSent {
    guard let id = await write(content, to: box, pass: pass, notAfter: notAfter) else {
      return .not
    }
    let dropped = await sendWaiting(to: box, atOnce: !content.mayWait && byDay)
    if dropped.contains(id) { return .not }
    return queued.contains { $0.id == id } ? .waiting : .gone
  }

  public func queue(_ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date)
    async throws(PostError)
  {
    _ = await write(content, to: box, pass: pass, notAfter: notAfter)
  }

  private func write(
    _ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date
  ) async -> String? {
    guard let mine = self.box else { return nil }
    made += 1
    let id = "\(mine.number).\(made)"
    let letter = StandInLetter(
      id: id, sender: mine.publicKey, day: today, content: content, order: UInt64(made))
    let note = SealedNote(bytes: await office.write(letter), shows: false)
    queued.append(
      (
        id, note, box, pass, notAfter, content.mayWait, content.isAnswer, false,
        content.isWritten
      ))
    return id
  }

  public func isWaiting(to box: BoxAddress, writtenOnly: Bool) async throws(PostError) -> Bool {
    let moment = now()
    return queued.contains {
      $0.box.number == box.number && (!writtenOnly || $0.isWritten && $0.by > moment)
    }
  }

  /// As the post office does.
  public func flush() async throws(PostError) { _ = await sendWaiting(to: nil, atOnce: false) }

  private func sendWaiting(to box: BoxAddress?, atOnce: Bool) async -> Set<String> {
    let moment = now()
    var dropped = Set(queued.filter { $0.by <= moment }.map(\.id))
    queued.removeAll { dropped.contains($0.id) }
    let turn = queued.filter {
      $0.isWritten ? atOnce : box.map { [number = $0.box.number] in number == $0.number } != false
    }
    for letter in turn.filter(\.isAnswer) + turn.filter({ !$0.isAnswer }) {
      do {
        let fresh = box != nil && !letter.again
        if letter.isWritten || fresh && byDay && !letter.mayWait && !letter.isAnswer {
          try await post.leave(letter.note, in: letter.box, pass: letter.pass)
        } else if byDay || letter.mayWait || letter.isAnswer {
          let at: Date
          if letter.isAnswer {
            at = Release.answer(after: moment, in: calendar) { $0 / 2 }
            due[letter.box.number] = at
          } else {
            let answered = due[letter.box.number]?.addingTimeInterval(-1) ?? moment
            at = Release.slot(after: max(moment, answered))
          }
          try await post.leave(letter.note, in: letter.box, pass: letter.pass, releasedAt: at)
        } else {
          continue
        }
        failing = nil
      } catch .offline {
        failing = failing ?? moment
        break
      } catch .notNow {
        continue
      } catch {
        dropped.insert(letter.id)
      }
      queued.removeAll { $0.id == letter.id }
    }
    for index in queued.indices { queued[index].again = true }
    if queued.isEmpty { failing = nil }
    return dropped
  }

  public func read(friends: Set<Data>) async throws(PostError) -> [Received] {
    guard box != nil else { return [] }
    do {
      try await tell()
      let early = tooEarly
      tooEarly = []
      for note in early + (try await post.collect()) { await take(note, friends: friends) }
    } catch {
      if unread.isEmpty, error != .notNow { throw error }
    }
    drop(allBut: friends)
    return unread
  }

  /// What's held from anyone who isn't a friend and hasn't said hello here is forgotten.
  private func drop(allBut friends: Set<Data>) {
    let welcome = Set(
      unread.compactMap { if case .hello = $0.content { $0.sender } else { nil } })
    unread.removeAll { !friends.contains($0.sender) && !welcome.contains($0.sender) }
  }

  private func take(_ note: SealedNote, friends: Set<Data>) async {
    guard let letter = await office.letter(note), today <= letter.day + 31,
      !seen.contains(letter.id)
    else { return }
    let known =
      friends.contains(letter.sender)
      || unread.contains {
        if case .hello = $0.content { $0.sender == letter.sender } else { false }
      }
    if !known, !invitations.isEmpty, !letter.content.isHello {
      tooEarly.append(note)
      return
    }
    seen.insert(letter.id)
    if case .hello(let hello) = letter.content {
      guard hello.box.publicKey == letter.sender else { return }
      if !known {
        guard let secret = hello.answering, invitations[secret] != nil,
          answered[secret] ?? letter.sender == letter.sender
        else { return }
        answered[secret] = letter.sender
      }
    } else {
      guard known else { return }
    }
    unread.append(
      Received(id: letter.id, sender: letter.sender, content: letter.content, order: letter.order))
  }

  public func done(_ ids: Set<String>) async throws(PostError) {
    unread.removeAll { ids.contains($0.id) }
  }

  public func failingSince() async throws(PostError) -> Date? {
    let moment = now()
    return queued.contains { $0.by > moment } ? failing : nil
  }

  public nonisolated func link(for invitation: Invitation) -> URL? {
    guard let hidden = try? JSONEncoder().encode(invitation) else { return nil }
    let look = invitation.look
    let path = "\(look.window.rawValue)/\(look.shape.rawValue)/\(look.frame.rawValue)"
    let fragment = hidden.map { String(format: "%02x", $0) }.joined()
    return URL(string: "https://example.invalid/w/\(path)#\(fragment)")
  }

  public nonisolated func invitation(from link: URL) -> Invitation? {
    guard let hex = link.fragment(), hex.count.isMultiple(of: 2) else { return nil }
    var bytes = Data()
    var rest = Substring(hex)
    while !rest.isEmpty {
      guard let byte = UInt8(rest.prefix(2), radix: 16) else { return nil }
      bytes.append(byte)
      rest = rest.dropFirst(2)
    }
    return try? JSONDecoder().decode(Invitation.self, from: bytes)
  }
}
