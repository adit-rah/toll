import Foundation
import Promises
import Testing

@testable import FriendsPages

/// The pictures' own cases, in the pictures' own words.
@Suite struct PictureTests {
  @Test func theEvening() {
    let page = draw(.friends, at(21, 45))
    #expect(
      page.said == [
        "Friends", "Invite", "Your window", "Rooftops", "Sam", "Evening there", "Noor",
        "Night there", "Leo", "Evening there", "Maya", "Daytime there", "Say goodnight to everyone",
      ])
    #expect(page.tab == .friends)
  }

  @Test func oneFriend() {
    #expect(
      draw(.oneFriend, at(21, 45)).said == [
        "Sam", "It’s evening there.", "More for Sam", "Say goodnight", "Tell them to go to bed",
      ])
  }

  @Test func moreForSam() {
    var now = at(18, 20)
    now.facts[.ownWindows] = Fact(
      [OwnWindow(WindowID(rawValue: "lake"), from: .bought)], source: .told, asOf: now.now)
    now.facts[.giftPrices] = Fact(
      [WindowPrice(WindowID(rawValue: "lake"), price: "$1.99")], source: .told, asOf: now.now)
    #expect(
      draw(.moreForFriend, now).said == [
        "More for Sam", "Send a note", "Big day tomorrow. Sleep well.", "Sleep in. You earned it.",
        "Talk tomorrow", "Turn in together", "Lend a window", "Give a window", "Settings for Sam",
      ])
    #expect(
      draw(.lendWindow, now).said == [
        "Lend Sam a window", "It’s theirs for tonight, and you keep yours.", "Mountain lake",
        "You bought it", "Lend Mountain lake",
      ])
    #expect(
      draw(.giveWindow, now).said == [
        "Give Sam a window", "They keep it for good. You pay once.", "Mountain lake", "$1.99",
      ])
  }

  @Test func goToBed() {
    let page = draw(.goToBed, at(22, 42) { $0.goToBed = [id(0)] })
    #expect(
      page.said == [
        "Sam says go to bed.", "Your apps would lock until 7:00 am.", "Lock apps now", "Not yet",
        "Sam isn’t told if you tap “Not yet”.",
      ])
  }

  @Test func afterTheLock() {
    let now = at(23, 11, state: locked(from: clock(23, 11)))
    #expect(
      draw(.sayGoodnight, now).said == [
        "Goodnight.", "Apps locked until 7:00 am.", "Say goodnight to Sam", "Say it to everyone",
        "Close",
      ])
    #expect(
      draw(.friends, now).said == [
        "Friends", "You can send notes again at 7:00 am.", "Sam", "Evening there", "Noor",
        "Night there", "Leo", "Evening there", "Maya", "Daytime there",
      ])
  }

  @Test func theMorning() {
    let page = draw(.friends, at(7, 5) { $0.notes = [id(0): .goodnight, id(1): .talkTomorrow] })
    #expect(
      page.said.prefix(8) == [
        "Friends", "Invite", "While you slept", "Sam", "Goodnight", "Noor", "Talk tomorrow",
        "Say good morning to both",
      ])
  }

  @Test func turningInTogether() {
    #expect(
      draw(.turnInTogether, at(18, 20)).said == [
        "Turn in together", "Your apps and Sam’s lock at the same moment, tonight only.",
        "10:30 pm", "10:45 pm", "11:00 pm", "11:10 pm", "Your usual time",
        "Yours lock then whatever Sam says.", "Ask Sam",
      ])
    let asked = at(18, 20) {
      $0.turnIns = [.init(friend: id(0), at: clock(23), stage: .theyAsk)]
    }
    #expect(
      draw(.turnInAsk, asked).said == [
        "Turn in with Sam at 11:00 pm?", "Your apps would lock then, tonight only.", "Yes",
        "Not tonight",
      ])
  }

  @Test func presents() {
    let lake = WindowID(rawValue: "lake")
    let now = at(18, 20) {
      $0.lent = .init(id: "l", friend: id(0), window: lake)
      $0.gifts = [.init(id: "g", friend: id(0), window: .init(rawValue: "orbit"))]
    }
    #expect(
      draw(.lentToYou, now).said == [
        "Sam lent you Mountain lake.", "It’s yours until morning.", "Hang it tonight", "Keep mine",
      ])
    #expect(
      draw(.givenToYou, now).said == [
        "Sam gave you Orbit.", "It’s yours to keep.", "Hang it", "Save it for later",
      ])
  }

  @Test func settings() {
    #expect(
      draw(.friendsSettings, at(18, 20)).said == [
        "Friends", "Say goodnight", "When I tap it", "By itself, at an hour I choose", "Never",
        "Friends can tell me to go to bed", "Show if it’s day or night for me", "Your window",
        "Who shows first", "Turn Friends off", "Yours will go up on theirs within a day.",
      ])
    #expect(
      draw(.whoShowsFirst, at(18, 20)).said == [
        "Who shows first", "Most in touch", "Friends you’ve swapped notes with lately",
        "My own order", "Drag them into place", "Always in the widget", "Sam", "Noor", "Leo",
        "Maya", "Only you see this. Everyone else takes turns in the widget.",
      ])
    #expect(
      draw(.friendOptions, at(18, 20)).said == [
        "Sam", "Name", "Sam", "Always in the widget", "Sam can tell me to go to bed",
        "Stop with Sam",
      ])
  }

  @Test func stopping() {
    let page = draw(.stopWithFriend, at(18, 20))
    #expect(page.said.first == "Stop with Sam?")
    #expect(
      page.said.suffix(5) == [
        "Get help staying safe", "Go quiet", "Sam still sees your window, by the clock",
        "Take both windows down", "Sam may notice that yours is gone",
      ])
    let safe = draw(.stayingSafe, at(18, 20)).said
    for words in [
      "Get help staying safe", "If you’re in danger now, call 9-1-1.", "In the US",
      "Call 1-800-799-7233, or text START to 88788. Any hour", "In Canada",
      "Find the line for your province at sheltersafe.ca",
    ] { #expect(safe.contains(words)) }
  }
}
