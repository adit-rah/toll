import Foundation
import InvitePages
import PostOffice
import Promises
import StandIns
import Synchronization
import Testing

@testable import InvitePage

/// What someone without the app is shown for this link: the file the server would give for it.
private func webPage(for link: URL) throws -> String {
  let store = try #require(URL(string: "https://example.invalid/app"))
  let site = Site(store: store, app: "TEAM.example.app").files()
  // Only the path is ever asked for. What makes the link work stays on their phone.
  let path = String(link.path.dropFirst()).replacingOccurrences(of: "w/", with: "")
  return try #require(site["\(path).html"], "no page at \(path)")
}

/// From a message to a hung window, on both phones, with the internet lost on the way.
private func walk(
  _ ada: Walker, _ noor: Walker, isLost: Bool = true, lose: () async -> Void,
  find: () async -> Void, later: (() -> Void)? = nil
) async throws {
  #expect(ada.title == "Friends")
  try await ada.press("Invite a friend")
  try await ada.press("Start fresh")
  try await ada.type("Noor")
  try await ada.press("Make the link")
  try await ada.press("Choose who to send it to")
  let link = try #require(ada.shared)
  try await ada.press("Done")

  // Noor has no app: the message leads to a page, which leads to the app and back to the message.
  let page = try webPage(for: link)
  #expect(page.contains("Get Dusk"))
  #expect(page.contains("I already have it"))
  #expect(page.contains("tap the link again"))
  let fragment = try #require(link.fragment())
  #expect(!page.contains(fragment))

  // Installed. They tap the link in the message again.
  await noor.open(link)
  #expect(noor.title == "Hang your window next to\u{a0}theirs?")
  await lose()
  try await noor.type("Ada")
  try await noor.press("Hang mine")
  #expect(noor.title == "Ada hung a window.")
  // Someone new: nothing goes back until they've said to start fresh, with or without the internet.
  try await noor.press("Start fresh")
  // Pressed once, with no internet: it's remembered, and happens when the app is next opened.
  try await noor.press(noor.shows.others.last?.label.text ?? "Done")
  await noor.look()
  #expect(noor.tiles == ["Ada"])
  if isLost {
    // Nothing of theirs is queued yet, so the page says what it's waiting for, not that it was sent.
    #expect(noor.shows.lead?.text.hasPrefix("Your window goes up") == true)
    await ada.look()
    #expect(ada.tiles.isEmpty)

    // The internet coming back sends nothing. The answer goes with their first note.
    await find()
    await noor.look()
    await ada.look()
    #expect(ada.tiles.isEmpty)
    await noor.writeGoodnight()
  }
  await noor.look()
  #expect(noor.shows.lead == nil)
  // The answer is held a few minutes, which a real server can't be hurried through.
  await ada.look()
  #expect(ada.tiles.isEmpty)
  guard let later else { return }
  later()
  await ada.look()
  #expect(ada.title == "Noor hung a window.")
  try await ada.press(ada.shows.others.isEmpty ? "Done" : "Later")
  #expect(ada.tiles == ["Noor"])
  await noor.look()
  #expect(noor.tiles == ["Ada"])
}

@Test func aMessageBecomesAHungWindow() async throws {
  let office = StandInPostOffice()
  let now = Date(timeIntervalSince1970: 1_800_014_400)
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = .gmt
  let clock = Mutex(now)
  let (first, second) = (
    StandInLetters(office, now: { clock.withLock { $0 } }),
    StandInLetters(office, now: { clock.withLock { $0 } })
  )
  let ada = Walker(first, now: now, calendar: calendar)
  let later = {
    clock.withLock { $0 += 16 * 60 }
    ada.now += 16 * 60
  }
  try await walk(
    ada, Walker(second, now: now, calendar: calendar),
    lose: { await office.goDown() }, find: { await office.goDown(false) }, later: later)
}

@Test func withTheInternetTheTapsThatSetUpCarryTheAnswer() async throws {
  let office = StandInPostOffice()
  let now = Date(timeIntervalSince1970: 1_800_014_400)
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = .gmt
  let clock = Mutex(now)
  let (first, second) = (
    StandInLetters(office, now: { clock.withLock { $0 } }),
    StandInLetters(office, now: { clock.withLock { $0 } })
  )
  let ada = Walker(first, now: now, calendar: calendar)
  let later = {
    clock.withLock { $0 += 16 * 60 }
    ada.now += 16 * 60
  }
  try await walk(
    ada, Walker(second, now: now, calendar: calendar),
    isLost: false, lose: {}, find: {}, later: later)
}

/// One person's two iPhones share what iCloud carries, and nothing else.
private struct Owner {
  let keys = MemorySafe()
  let wire: FlakyWire
  let now: Date
  let calendar: Calendar

  func iPhone(
    wait: (@Sendable () async throws -> ICloudWait)? = nothingInICloud
  ) throws -> Walker {
    let links = try #require(URL(string: "https://example.invalid"))
    let (now, calendar) = (now, calendar)
    let post = Post(
      wire: wire, keys: keys, kept: MemorySafe(), links: links, now: { now },
      calendar: { calendar }, pause: { _ in })
    return Walker(post, now: now, calendar: calendar, wait: wait)
  }
}

@Test(.enabled(if: localServer != nil)) func theSameWalkThroughTheServerAndOnToANewIPhone()
  async throws
{
  let url = try #require(localServer)
  let now = Date()
  // By day wherever this runs, so nothing is held back.
  var day = Calendar(identifier: .gregorian)
  day.timeZone = try #require(
    TimeZone(secondsFromGMT: (12 - Int(now.timeIntervalSince1970 / 3600) % 24) * 3600))
  let ada = Owner(wire: FlakyWire(url), now: now, calendar: day)
  let noor = Owner(wire: FlakyWire(url), now: now, calendar: day)
  let (adas, noors) = (try ada.iPhone(), try noor.iPhone())
  try await walk(
    adas, noors, lose: { noor.wire.isLost.withLock { $0 = true } },
    find: { noor.wire.isLost.withLock { $0 = false } })

  // Noor's next iPhone has their keys, and asks before taking Friends over.
  let next = try noor.iPhone(wait: nil)
  try await next.press("Invite a friend")
  #expect(next.title == "Use Friends on this iPhone?")
  try await next.press("Use it here")
  await next.look()
  // The window comes along. The name they typed stays on the old phone.
  #expect(next.tiles == ["Friend"])
  await noors.look()
  #expect(noors.title == "Use Friends on this iPhone?")
}
