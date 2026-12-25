import Foundation
import Promises

/// A post office in memory, for several made-up phones.
public actor StandInPostOffice {
  private var boxes: [BoxAddress: (notes: [SealedNote], passes: Set<WritePass>)] = [:]
  private var made = 0
  public init() {}

  fileprivate func open() -> BoxAddress {
    made += 1
    let box = BoxAddress(number: "\(made)", publicKey: Data([UInt8(made % 256)]))
    boxes[box] = ([], [])
    return box
  }
  fileprivate func leave(_ note: SealedNote, in box: BoxAddress, _ pass: WritePass)
    throws(PostError)
  {
    guard note.bytes.count == SealedNote.length else { throw .notANote }
    guard let held = boxes[box] else { throw .boxGone }
    guard held.passes.contains(pass) else { throw .refused }
    boxes[box]?.notes.append(note)
  }
  fileprivate func collect(_ box: BoxAddress) throws(PostError) -> [SealedNote] {
    guard let held = boxes[box] else { throw .boxGone }
    boxes[box]?.notes = []
    return held.notes
  }
  fileprivate func set(_ pass: WritePass, _ allowed: Bool, in box: BoxAddress) throws(PostError) {
    guard boxes[box] != nil else { throw .boxGone }
    if allowed { boxes[box]?.passes.insert(pass) } else { boxes[box]?.passes.remove(pass) }
  }
  fileprivate func close(_ box: BoxAddress) { boxes[box] = nil }
}

/// One phone's side of it.
public actor StandInPost: PostPart {
  private let office: StandInPostOffice
  private var box: BoxAddress?
  public init(_ office: StandInPostOffice) { self.office = office }

  private func mine() throws(PostError) -> BoxAddress {
    guard let box else { throw .boxGone }
    return box
  }
  public func openBox(deliverTo token: Data?) async throws(PostError) -> BoxAddress {
    if let box { return box }
    let new = await office.open()
    box = new
    return new
  }
  public func leave(_ note: SealedNote, in box: BoxAddress, pass: WritePass) async throws(PostError)
  { try await office.leave(note, in: box, pass) }
  public func collect() async throws(PostError) -> [SealedNote] {
    try await office.collect(try mine())
  }
  public func allow(_ pass: WritePass) async throws(PostError) {
    try await office.set(pass, true, in: try mine())
  }
  public func refuse(_ pass: WritePass) async throws(PostError) {
    try await office.set(pass, false, in: try mine())
  }
  public func closeBox() async throws(PostError) {
    if let box { await office.close(box) }
    box = nil
  }
}
