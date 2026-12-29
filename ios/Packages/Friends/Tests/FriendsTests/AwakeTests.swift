import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

/// Someone with both phones in their hands, trying to find out whether the other was up.
struct AwakeTests {
  /// All that could be tapped, so nothing is forgotten when a command is added.
  static func everything(_ id: UUID, link: URL, now: Date) -> [FriendCommand] {
    let all: [FriendCommand] =
      [
        .begin, .startFresh, .useHere, .invite("Zebedee"), .openLink(link), .doneWithLink,
        .acceptInvitation(link, named: "Zebedee", sea),
        .endInvitation("none"), .letBack("none", true), .sawHung(id), .choseWindow,
        .keep(id, named: "Zebedee"),
        .nameThem(id, "Zebedee"), .pin(id, true), .mayTell(id, false), .doneWithGoToBed(id),
        .askToTurnIn(at: now.addingTimeInterval(1800), with: id),
        .answerTurnIn(with: id, yes: true),
        .doneWithTurnIn(id), .lend(.openSea, to: id), .give(.openSea, receipt: Data([1]), to: id),
        .doneWithPresent("none"), .checkedGift("none", isReal: true), .setLook(sea),
        .sayGoodnight(.byItself),
        .goOutAt(TimeOfDay(22, 40)),
        .mayTellMeToGoToBed(false), .showFirst(.myOrder([id])), .shareTimeZone(false),
      ] + Note.allCases.map { .send($0, to: id) }
    for command in all {
      switch command {
      case .begin, .startFresh, .useHere, .invite, .openLink, .doneWithLink, .acceptInvitation,
        .endInvitation, .letBack, .keep, .sawHung,
        .choseWindow, .nameThem, .pin, .mayTell, .doneWithGoToBed, .askToTurnIn, .answerTurnIn,
        .doneWithTurnIn, .lend, .give, .doneWithPresent, .checkedGift, .setLook, .sayGoodnight,
        .goOutAt,
        .mayTellMeToGoToBed, .showFirst, .shareTimeZone, .send, .turnOff, .goQuiet, .hearAgain,
        .takeDown:
        break
      }
    }
    return all
  }

  /// What goes then is held by the server, and given out by day.
  @Test func onlyWhatMayWaitLeavesBetweenMidnightAndFive() async throws {
    let two = try await Pair()
    let id = try two.ada.friend().id
    guard case .link(let link) = await two.sam.desk.invite("Someone", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    let sent = two.ada.letters.sent.count
    for minute in stride(from: 0, to: 300, by: 20) + [299] {
      two.clock.now = at(11, 0, minute)
      for command in Self.everything(id, link: link, now: two.clock.now) {
        await two.ada.tap(command)
      }
      await two.ada.look()
      #expect(await two.ada.desk.invite("Late", at: two.clock.now) == .byDay)
      #expect(!two.ada.now.mayWrite)
      let urgent = two.ada.letters.sent.dropFirst(sent).filter { !$0.content.mayWait }
      #expect(urgent.isEmpty, "minute \(minute)")
    }
    // Nor does any note, ask or loan written in the night go in the morning.
    for hour in 5..<24 {
      two.clock.now = at(11, hour)
      await two.ada.look()
    }
    let urgent = two.ada.letters.sent.dropFirst(sent).filter { !$0.content.mayWait }
    #expect(urgent.isEmpty)
  }

  /// The day before is the same. In the night one of them does everything there is to do, or sleeps.
  /// The other's phone shows the same at every look until noon.
  @Test(arguments: ["America/Toronto", "Asia/Kolkata", "America/Vancouver", "Australia/Sydney"])
  func aRestlessNightLooksLikeAnyOther(zone: String) async throws {
    var seen: [[String]] = []
    for isUp in [true, false] {
      // By day in all four places.
      let two = try await Pair(samIn: zone, hung: false)
      two.clock.now = at(9, 18, 30)
      try await two.hang()
      let id = try two.ada.friend().id
      guard case .link(let link) = await two.sam.desk.invite("Someone", at: two.clock.now) else {
        Issue.record("no link")
        return
      }
      two.clock.now = at(10, 22)
      await two.ada.tap(.send(.goodnight, to: id))
      await two.sam.look()
      var lines: [String] = []
      for step in 0..<84 {
        // Up to noon the next day, by their clock.
        two.clock.now = at(10, 22).addingTimeInterval(Double(step) * 600)
        let hour = calendar().component(.hour, from: two.clock.now)
        if isUp, hour < 5 {
          for command in Self.everything(id, link: link, now: two.clock.now) {
            await two.ada.tap(command)
          }
        }
        // Whoever got up opens the app first thing.
        if isUp || hour >= 11 { await two.ada.look() }
        await two.sam.look()
        lines.append("\(step) \(two.sam.now)")
      }
      seen.append(lines)
    }
    let differ = zip(seen[0], seen[1]).first { $0 != $1 }
    #expect(differ == nil, "\(String(describing: differ))")
  }

  /// A window that's changed says so at noon, whatever the hour it was changed or came.
  @Test(arguments: [5, 7, 10, 13, 18, 22, 23])
  func aChangeShowsAtNoon(hour: Int) async throws {
    let two = try await Pair()
    two.clock.now = at(12, hour, 20)
    await two.ada.tap(.setLook(sea))
    await two.ada.tap(.shareTimeZone(false))
    for step in 0..<100 {
      two.clock.now = at(12, hour, 20).addingTimeInterval(Double(step) * 1800)
      await two.both()
      let ada = try two.sam.friend()
      // Held to noon or 6 pm, then like any change it shows at the next noon.
      let changed = two.clock.now >= (hour < 13 ? at(13, 12) : at(14, 12))
      #expect((ada.look == sea) == changed && (ada.timeZone == nil) == changed)
    }
  }

  @Test func everyWindowIsDarkAfterMidnightWhereTheyAre() async throws {
    for zone in ["America/Toronto", "Asia/Kolkata", "America/Vancouver", "Australia/Sydney"] {
      for hour in 0..<24 {
        for goodnight in [nil, night(10), night(11), night(12)] {
          for out in [nil, TimeOfDay(22), TimeOfDay(3), TimeOfDay(10)] {
            let seen = Seen(look: sea, timeZone: zone, goesOutAt: out)
            let window = Hours.window(
              of: seen, goodnight: goodnight, at: at(11, hour, 30, zone), calendar())
            if hour < 6 {
              #expect(window.hour == .night && !window.lightIsOn)
            } else if hour < 18 {
              // By day it's on whatever was said, so it's never a sign of anyone.
              #expect(window.lightIsOn)
            } else {
              let isOut = goodnight == night(11) || (out == TimeOfDay(22) && hour >= 22)
              #expect(window.hour == .evening && window.lightIsOn == !isOut)
            }
          }
        }
      }
    }
  }

  @Test func byItselfGoesOutAtTheHourTheyChoseAndSendsNothing() async throws {
    let two = try await Pair()
    await two.ada.tap(.goOutAt(TimeOfDay(22, 30)))
    await two.ada.tap(.sayGoodnight(.byItself))
    two.toSlot()
    await two.both()
    let sent = two.ada.letters.sent.count
    for day in 12...14 {
      for (hour, minute, isOn) in [(21, 0, true), (22, 29, true), (22, 30, false), (23, 50, false)]
      {
        two.clock.now = at(day, hour, minute)
        await two.both()
        #expect(try two.sam.window().lightIsOn == isOn, "\(day) \(hour):\(minute)")
      }
    }
    #expect(two.ada.letters.sent.count == sent)
  }

  @Test func aGoodnightPutsTheLightOutUntilMorning() async throws {
    let two = try await Pair()
    two.clock.now = at(10, 21)
    #expect(try two.sam.window().lightIsOn)
    await two.ada.tap(.send(.goodnight, to: try two.ada.friend().id))
    await two.sam.look()
    #expect(try two.sam.window() == FriendWindow(look: rooftops, hour: .evening, lightIsOn: false))
    // Whatever they send after it, it stays out.
    two.clock.now = at(10, 23)
    await two.ada.tap(.send(.bigDay, to: try two.ada.friend().id))
    await two.both()
    #expect(try !two.sam.window().lightIsOn)
    two.clock.now = at(11, 6)
    #expect(try two.sam.window() == FriendWindow(look: rooftops, hour: .morning, lightIsOn: true))
    two.clock.now = at(11, 19)
    #expect(try two.sam.window().lightIsOn)
  }

  /// A goodnight that couldn't go before midnight never goes: in the morning it would say that it was
  /// written in the night.
  @Test func aNoteWrittenWithNoInternetIsDroppedAtMidnight() async throws {
    let two = try await Pair()
    two.clock.now = at(10, 23)
    await two.office.goDown()
    for note in Note.allCases { await two.ada.tap(.send(note, to: try two.ada.friend().id)) }
    await two.ada.look()
    #expect(two.ada.now.isOffline)
    await two.office.goDown(false)
    two.clock.now = at(11, 7)
    await two.both()
    #expect(two.sam.now.notes.isEmpty && two.sam.now.goToBed.isEmpty && !two.ada.now.isOffline)
  }

  /// Nothing says a note was opened: the sender's phone is the same whether it was or not.
  @Test func openingANoteChangesNothingForWhoeverSentIt() async throws {
    var seen: [String] = []
    for opens in [true, false] {
      let two = try await Pair()
      let id = try two.ada.friend().id
      two.clock.now = at(10, 22)
      await two.ada.tap(.send(.goToBed, to: id))
      await two.ada.tap(.askToTurnIn(at: at(10, 23), with: id))
      if opens {
        await two.sam.look()
        await two.sam.tap(.doneWithGoToBed(try two.sam.friend().id))
      }
      two.clock.now = at(10, 22, 30)
      await two.ada.look()
      seen.append("\(two.ada.now)")
    }
    #expect(seen[0] == seen[1])
  }

  /// A link is answered in the evening. Whether whoever made it opens the app at 5:30 am or at 11:00
  /// is nowhere on the other phone.
  @Test func writingBackShowsNothingUntilNoon() async throws {
    var seen: [[String]] = []
    for early in [true, false] {
      let two = try await Pair(hung: false)
      guard case .link(let link) = await two.ada.desk.invite("Sam", at: two.clock.now) else {
        Issue.record("no link")
        return
      }
      two.clock.now = at(10, 21)
      await two.sam.tap(.acceptInvitation(link, named: "Ada", sea))
      seen.append([])
      for minutes in stride(from: 0, to: 14 * 60, by: 30) {
        two.clock.now = at(10, 22).addingTimeInterval(Double(minutes) * 60)
        if early ? minutes == 450 : minutes == 780 { await two.ada.look() }
        await two.sam.look()
        if minutes < 780 { seen[seen.count - 1].append("\(minutes) \(two.sam.now)") }
      }
    }
    #expect(seen[0] == seen[1])
  }

  /// Taken down at 5:30 am or not at all: until noon it's the same phone, and everything done to
  /// them still seems to go.
  @Test func beingTakenDownShowsNothingUntilNoon() async throws {
    var seen: [[String]] = []
    for goes in [true, false] {
      let two = try await Pair()
      let ada = try two.sam.friend().id
      _ = await two.sam.desk.invite("Noor", at: two.clock.now)
      two.clock.now = at(10, 22)
      await two.ada.tap(.askToTurnIn(at: at(11, 9), with: try two.ada.friend().id))
      await two.sam.look()
      seen.append([])
      for minutes in stride(from: 0, to: 14 * 60, by: 30) {
        two.clock.now = at(10, 22).addingTimeInterval(Double(minutes) * 60)
        if goes, minutes == 450 {
          await two.ada.tap(.takeDown(try two.ada.friend().id))
        }
        await two.sam.look()
        var line = "\(minutes) \(two.sam.now)"
        if minutes == 600 {
          line += " \(await two.sam.tap(.send(.bigDay, to: ada)))"
          line += " \(await two.sam.tap(.answerTurnIn(with: ada, yes: true)))"
          line += " \(await two.sam.tap(.nameThem(ada, "A")))"
        }
        seen[seen.count - 1].append(line)
      }
      // Held until noon, and like any change it shows at the next one.
      two.clock.now = at(11, 13)
      await two.sam.look()
      two.clock.now = at(12, 12)
      #expect(two.sam.now.friends.isEmpty == goes)
      // Nobody here removed anyone, so a link for someone else stands.
      #expect(two.sam.now.invited.map(\.hasEnded) == [false])
    }
    #expect(seen[0] == seen[1])
  }
}
