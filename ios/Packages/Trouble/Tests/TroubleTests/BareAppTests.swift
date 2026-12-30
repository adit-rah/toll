import Foundation
import Pages
import Promises
import StageRules
import Testing

@testable import PlainPages
@testable import Trouble

@MainActor private final class Phone: BarePhone {
  var opened: [URL] = []
  var shared: [[String]] = []
  func open(_ link: URL) { opened.append(link) }
  func share(_ lines: [String]) { shared.append(lines) }
}

extension PageID {
  fileprivate static let bare = PageID("bare")
  fileprivate static let help = PageID("help")
  fileprivate static let missing = PageID("missing")
}

/// Pages with one button of each kind.
private enum Bare: Feature {
  struct State: Sendable, Equatable {}
  static let pages: [PageID] = [.bare]
  static let again = try? OwnCommand("app", "tryAgain")
  static func start(_ page: PageID, _ now: Snapshot) -> State { State() }
  static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let state = "\(now.lock.state)".prefix { $0 != "(" }
    return Page(
      id, .list, title: Phrase(String(state)), main: PageButton("again", Phrase("a"), .main),
      others: ["urgent", "help", "missing", "ask", "share"].map { PageButton($0, Phrase($0)) },
      finePrint: now.lock.hasNoTimerToLock ? Phrase("may not") : nil)
  }
  static func tap(_ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    switch input {
    case .tap("again"): again.map { [.send(.own($0))] } ?? []
    case .tap("urgent"): [.send(.lock(.unlock(.urgent)))]
    case .tap("help"): [.go(.help)]
    case .tap("missing"): [.go(.missing)]
    case .tap("ask"): [.ask(.chooseContact)]
    case .tap("share"): [.share(.report(["one", "two"]))]
    default: []
    }
  }
}

private enum Help: Feature {
  struct State: Sendable, Equatable {}
  static let pages: [PageID] = [.help]
  static func start(_ page: PageID, _ now: Snapshot) -> State { State() }
  static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    Page(id, .list, wayOut: .back, main: PageButton("call", Phrase("call"), .main))
  }
  static func tap(_ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  { input == .tap("call") ? [.send(.lock(.unlock(.urgent))), .call("+1 (867) 979-1111")] : [] }
}

@MainActor @Suite struct BareAppTests {
  private let phone = Phone()

  private func app(_ door: PretendDoor, again: @escaping () -> Void = {}) -> BareApp {
    BareApp(
      FeatureList().adding(Bare.self).adding(Help.self), at: .bare, door: door, phone: phone,
      snag: .didntOpen(times: 2, last: now, app: "1", iOS: "26", phone: "iPhone1,1"),
      clock: { now }, calendar: Calendar(identifier: .gregorian), again: again)
  }

  @Test func untilIPhoneHasAnsweredItIsntKnown() async {
    let app = app(PretendDoor())
    #expect(app.page?.title?.text == "broken" && !app.hasLooked)
    await app.look()
    #expect(app.page?.title?.text == "locked" && app.hasLooked)
  }

  @Test func iPhoneNotAnsweringShowsThePageAllTheSame() async {
    let app = app(PretendDoor(.init(iPhoneHangs: true)))
    await app.look()
    #expect(app.page?.title?.text == "broken" && app.hasLooked)
  }

  /// Just after a restart iPhone may not have read its shields back.
  @Test func noShieldsIsntUnlockedWhileWhatsSavedSaysShut() async {
    let app = app(PretendDoor(.init(isLocked: false, isSavedShut: true)))
    await app.look()
    #expect(app.page?.title?.text == "broken")
    #expect(app.page?.others.contains { $0.id == "urgent" } == true)
    await app.tap("urgent")
    await app.look()
    #expect(app.page?.title?.text == "open")
  }

  @Test func urgentOpensAndSaysWhenNothingWillLockAgain() async {
    let door = PretendDoor(.init(lockSays: nil, lockOpens: false, takesTimer: false))
    let app = app(door)
    await app.look()
    await app.tap("urgent")
    #expect(app.page?.title?.text == "open" && app.page?.finePrint?.text == "may not")
    // Locked again after all, so it's no longer true.
    door.way.withLock { $0.isLocked = true }
    await app.look()
    #expect(app.page?.title?.text == "locked" && app.page?.finePrint == nil)
  }

  /// A page nobody draws and a question nobody asks have no button here.
  @Test func onlyWhatWorksHereIsDrawn() {
    #expect(app(PretendDoor()).page?.others.map(\.id) == ["urgent", "help", "share"])
  }

  @Test func aCallGoesAheadWithTheLockStuck() async throws {
    let app = app(PretendDoor(.init(lockHangs: true)))
    await app.tap("help")
    #expect(app.page?.id == .help)
    let took = await ContinuousClock().measure { await app.tap("call") }
    #expect(phone.opened.map(\.absoluteString) == ["tel:+18679791111"] && took < .seconds(1.5))
    app.goBack()
    #expect(app.page?.id == .bare)
  }

  /// "It's urgent" may take seconds. Help and a call don't wait for it, and apps are opened once.
  @Test func helpIsFreeWhileAppsAreBeingOpened() async {
    let door = PretendDoor(.init(lockHangs: true))
    /// Whether apps were still locked when the app was started again.
    var wereLocked: [Bool] = []
    let app = app(door) { wereLocked.append(door.isLocked) }
    let urgent = Task { await app.tap("urgent") }
    while !app.busy.contains("urgent") { await Task.yield() }
    await app.tap("help")
    #expect(app.page?.id == .help)
    let took = await ContinuousClock().measure { await app.tap("call") }
    #expect(phone.opened.count == 1 && took < .seconds(1.5))
    app.goBack()
    await app.tap("again")
    #expect(wereLocked == [false])
    await urgent.value
    #expect(door.asked.filter { $0 == "lock" }.count == 1)
  }

  /// A look from before "It's urgent" says "locked" too late to be believed.
  @Test func anOldLookIsNotBelieved() async {
    let door = PretendDoor(.init(lockHangs: true))
    let app = app(door)
    let urgent = Task { await app.tap("urgent") }
    while !app.busy.contains("urgent") { await Task.yield() }
    await app.look()
    #expect(app.hasLooked && app.page?.title?.text == "broken")
    await urgent.value
    #expect(app.page?.title?.text == "open")
  }

  @Test func sharingAndTryingAgainReachTheirOwners() async {
    var tried = 0
    let app = app(PretendDoor()) { tried += 1 }
    await app.tap("share")
    await app.tap("again")
    #expect(phone.shared == [["one", "two"]] && tried == 1)
  }

  /// The way out of nowhere leads nowhere, and never to a page of the app that didn't start.
  @Test func backOnTheFirstPageStays() {
    let app = app(PretendDoor())
    app.goBack()
    #expect(app.page?.id == .bare)
  }
}
