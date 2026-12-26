import Foundation
import Promises
import Testing

@testable import SavedFiles
@testable import Start

private struct Silent: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

/// The sky follows the phone from one time zone to another, with the app still open.
@MainActor @Test func theSkyIsThatOfTheZoneThePhoneIsIn() async {
  final class Where {
    var zone = "America/Toronto"
  }
  let here = Where()
  let host = AppHost(
    Starter(PretendStart(Phone())), phone: Silent(), keepers: [],
    clock: { Date(timeIntervalSince1970: 1_798_140_000) },
    calendar: {
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = TimeZone(identifier: here.zone) ?? .gmt
      return calendar
    })
  await host.refresh()
  #expect(host.snapshot().sky.city == "Toronto")
  here.zone = "Europe/Madrid"
  #expect(host.snapshot().sky.city == "Madrid")
}
