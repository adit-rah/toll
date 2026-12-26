import CantSleepPages
import Foundation
import Promises
import Start
import Testing

@testable import SavedFiles
@testable import StartDevice

/// "Delete everything" that iPhone cut off, and the next opening, which finishes it. Whoever keeps
/// something for the pages is made before that, over files that are still there.
@MainActor struct LaunchAfterDeletionTests {
  enum Way: CaseIterable { case atTheNextOpening, whileItsOpen }

  @Test(.timeLimit(.minutes(2)), arguments: Way.allCases)
  func itIsLikeANewPhone(_ way: Way) async throws {
    let (new, old, used) = (try OnePhone(), try OnePhone(), try OnePhone())
    defer { for phone in [new, old, used] { phone.remove() } }
    try old.fill()
    try used.fill()
    try used.fillWhatWaits()
    if way == .atTheNextOpening { try used.cutOffADeletion() }

    // What there is to see on a phone with those files, and not on a new one.
    let nothing = await new.opened().snapshot()
    let before = Fields.flat(await old.opened().snapshot().own)
      .filter { Fields.flat(nothing.own)[$0.key] != $0.value }
    #expect(before.count >= 8, "\(before.keys.sorted())")

    var seen: [Snapshot] = []
    let host = used.host()
    if way == .whileItsOpen { await host.refresh() }
    used.files.meanwhile.withLock { $0 = { await MainActor.run { seen.append(host.snapshot()) } } }
    if way == .atTheNextOpening {
      seen.append(host.snapshot())
      await host.refresh()
    } else {
      _ = await host.carryOut(.send(.lock(.deleteEverything)))
    }
    #expect(seen.count > 1)
    let after = host.snapshot()
    #expect(Fields.flat(after.own) == Fields.flat(nothing.own))
    #expect(after.facts == nothing.facts)
    // The answers they had just now may show until the files are going, and never at an opening.
    if way == .atTheNextOpening {
      for snapshot in seen {
        // A file nobody may read yet counts as asked, which is all there is to see of that one.
        let shown = Fields.flat(snapshot.own)
          .filter { before[$0.key] == $0.value && $0.key != ".held.health" }
        #expect(shown.isEmpty, "\(shown.keys.sorted())")
      }
    }

    // The next taps bring nothing back with them.
    #expect(try used.kept() == [:])
    let fresh = new.host()
    await fresh.refresh()
    for host in [host, fresh] { try await tap(host) }
    let kept = try used.kept()
    #expect(try kept == new.kept())
    #expect(kept.count > 2)
  }

  /// Only a reminder was left, and what's there now was set up since.
  @Test func leftoversKeepNobodyFromTheirFiles() async throws {
    let (old, used) = (try OnePhone(), try OnePhone())
    defer { for phone in [old, used] { phone.remove() } }
    try old.fill()
    try used.fill()
    try used.cutOffADeletion(left: [.notifications])
    let host = used.host()
    let first = host.snapshot().own
    #expect(Fields.flat(first) == Fields.flat(old.host().snapshot().own))
    await host.refresh()
    #expect(host.snapshot().own == first)
  }

  private func tap(_ host: AppHost) async throws {
    for command in [
      try OwnCommand("keptTimes", "lights"),
      try OwnCommand(VoiceCommand.part, VoiceCommand.name(.gardens)),
      try OwnCommand("leaving", Made.leaving),
    ] {
      _ = await host.carryOut(.send(.own(command)))
    }
  }
}
