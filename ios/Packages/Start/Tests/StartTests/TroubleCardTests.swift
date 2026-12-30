import AllPages
import Foundation
import Pages
import Promises
import Synchronization
import Testing

@testable import Start

private let utc: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = .gmt
  return calendar
}()

private struct NobodyToAsk: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { true }
  func text(_ number: String) async -> Bool { true }
  func open(_ link: URL) async -> Bool { true }
  func share(_ shared: Shared) async {}
}

/// Something has been lost, until someone has read that it has.
private final class Lost: TroublePart {
  private let heardAt = Mutex<Date?>(nil)
  var heard: Date? { heardAt.withLock { $0 } }
  func snag() -> Snag? {
    Snag(app: "1", iOS: "26", phone: "x", events: [.init(.lost, times: 1, last: nil)])
  }
  func toTell(at now: Date, in calendar: Calendar, isNight: Bool) -> Snag.What? {
    heard == nil ? .lost : nil
  }
  func heard(at now: Date) async { heardAt.withLock { $0 = now } }
  func look() async {}
}

/// The card about the app itself, from the page's button to the part that remembers it was read.
@MainActor struct TroubleCardTests {
  private let now = Date(timeIntervalSince1970: 1_798_140_000)
  private let page = PageID("snag")

  private func host(_ trouble: Lost?) async -> AppHost {
    let now = now
    let host = AppHost(
      Starter(PretendStart()), phone: NobodyToAsk(), keepers: [], sky: .toronto, clock: { now },
      calendar: { utc }, trouble: trouble)
    await host.refresh()
    return host
  }

  private func notNow<F: Feature>(_ feature: F.Type, _ now: Snapshot) -> [PageStep] {
    var state = feature.start(page, now)
    return feature.tap(.tap("notNow"), on: page, &state, now)
  }

  @Test func onceReadItIsntToldAgainAndCanStillBeShared() async throws {
    let trouble = Lost()
    let host = await host(trouble)
    #expect(host.snapshot().snagToTell == .lost)
    let card = try #require(AllPages.features.first { $0.pages.contains(page) })
    for step in notNow(card, host.snapshot()) { _ = await host.carryOut(step) }
    #expect(trouble.heard == now)
    #expect(host.snapshot().snagToTell == nil && host.snapshot().snag != nil)
  }

  @Test func thingsAnEarlierVersionSavedAreSaidToBeLostUntilItsRead() async throws {
    var phone = Phone()
    phone.lost = true
    let pretend = PretendStart(phone)
    let now = now
    let host = AppHost(
      Starter(pretend), phone: NobodyToAsk(), keepers: [], sky: .toronto, clock: { now },
      calendar: { utc })
    await host.refresh()
    #expect(host.snapshot().snagToTell == .lost)
    let card = try #require(AllPages.features.first { $0.pages.contains(page) })
    for step in notNow(card, host.snapshot()) { _ = await host.carryOut(step) }
    #expect(host.snapshot().snagToTell == nil)
    #expect(await !pretend.isLost())
  }

  @Test func withNobodyLookingNothingIsTold() async {
    let now = await host(nil).snapshot()
    #expect(now.snagToTell == nil && now.snag == nil)
  }
}
