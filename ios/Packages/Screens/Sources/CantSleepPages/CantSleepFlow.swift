import Foundation
import Promises
import Words

extension PageID {
  public static let cantSleep = PageID("cant-sleep")
  public static let outOfBed = PageID("out-of-bed")
  public static let listen = PageID("listen")
  public static let help = PageID("help")
  public static let notCalled = PageID("not-called")
  public static let whatTheVoiceNames = PageID("voice-names")
  public static let someoneToCall = PageID("someone-to-call")
}

/// For someone awake at night. Nothing here shows a time, or says how late it is.
public enum CantSleepFlow: Feature {
  public static let pages: [PageID] = [
    .cantSleep, .outOfBed, .listen, .help, .notCalled, .whatTheVoiceNames, .someoneToCall,
  ]

  public struct State: Sendable, Equatable {
    /// When they last tapped "Play something", until whatever speaks has written that down.
    var asked: Date?
    var topic: VoiceTopic?
    var notCalled: NotCalled?
  }

  static let words = CantSleepWords()
  static var shared: SharedWords { SharedWords() }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    switch id {
    case .outOfBed where mayGetUp(now): outOfBed
    // Reached by a link from before they answered the health question.
    case .outOfBed: awake(id, now, wayOut: .back)
    case .listen: listening(isPlaying(state, now))
    case .help: HelpPage.page(now)
    case .notCalled: NotCalledPage.page(state.notCalled ?? .cantDial(SomeoneToCall(name: "Maximiliana Featherstonehaugh", number: "+44 (0)20 7946 0958")), now)
    case .whatTheVoiceNames: voiceNames(state, now)
    case .someoneToCall: HelpPage.someone(now)
    default: awake(id, now, wayOut: .close)
    }
  }

  /// A "yes" to the health question takes away every word about getting up.
  static func mayGetUp(_ now: Snapshot) -> Bool { !now.situation.contains(.healthCaution) }

  private static func awake(_ id: PageID, _ now: Snapshot, wayOut: Page.WayOut) -> Page {
    let up = PageButton("up", words.whatToDo, .outline)
    return Page(
      id, .whole, wayOut: wayOut, title: shared.canSleepQuestion,
      lead: mayGetUp(now) ? words.getUp : nil,
      others: (mayGetUp(now) ? [up] : [])
        + [PageButton("play", words.play, .outline), helpButton], light: .awakeAtNight)
  }

  private static var helpButton: PageButton {
    PageButton("help", shared.callOrTextForHelp, .outline)
  }

  private static var outOfBed: Page {
    Page(
      .outOfBed, .whole, wayOut: .back, title: words.sitSomewhere, lead: words.readOrRest,
      others: [PageButton("black", words.makeBlack, .outline), helpButton], light: .awakeAtNight)
  }

  private static func listening(_ isPlaying: Bool) -> Page {
    let button =
      isPlaying
      ? PageButton("stop", words.stop, .outline) : PageButton("play", words.play, .outline)
    return Page(
      .listen, .whole, wayOut: .back, title: words.picture, lead: words.faceDown,
      others: [button, helpButton], light: .awakeAtNight)
  }

  /// Chosen by day. Left open into the night it asks nothing, and offers to play.
  private static func voiceNames(_ state: State, _ now: Snapshot) -> Page {
    let isNight = now.lock.isNight
    let choices = VoiceTopic.allCases.map { Choice($0.rawValue, words.name(of: $0)) }
    let chosen = state.topic ?? now.own.voiceTopic
    return Page(
      .whatTheVoiceNames, .list, wayOut: .back, title: words.whatToName, lead: words.oneAtATime,
      parts: isNight
        ? [] : [.choices(id: "topic", choices, chosen: [chosen.rawValue], many: false)],
      main: isNight
        ? PageButton("play", words.play, .main) : PageButton("save", shared.save, .main))
  }

  // MARK: - What a tap does

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .leftAlone: return now.lock.isNight ? [.fade] : []
    case .tap("up"): return [.go(.outOfBed)]
    case .tap("black"): return [.fade]
    case .tap("play"):
      // Already playing: the page with "Stop", and it isn't started again.
      let starts = isPlaying(state, now) ? [] : own(VoiceCommand.part, VoiceCommand.play)
      if !starts.isEmpty { state.asked = now.now }
      return starts + (page == .listen ? [] : [.go(.listen)])
    case .tap("stop"): return stop(&state) + [.back]
    case .tap("help"):
      // Nobody should have to hear it while they look for a number, or after the call.
      return (isPlaying(state, now) ? stop(&state) : []) + [.go(.help)]
    case .choose("topic", let topic):
      state.topic = VoiceTopic(rawValue: topic)
      return []
    case .tap("save"):
      let topic = state.topic ?? now.own.voiceTopic
      return own(VoiceCommand.part, VoiceCommand.name(topic)) + [.back]
    default: return HelpPage.tap(input, on: page, &state.notCalled, now)
    }
  }

  private static func stop(_ state: inout State) -> [PageStep] {
    state.asked = nil
    return own(VoiceCommand.part, VoiceCommand.stop)
  }

  static func isPlaying(_ state: State, _ now: Snapshot) -> Bool {
    now.own[.listening].map { !$0.isOver(at: now.now) }
      ?? state.asked.map { now.now < $0.addingTimeInterval(VoiceNumbers.playsFor) } ?? false
  }

  static func own(_ part: String, _ command: some Encodable) -> [PageStep] {
    (try? OwnCommand(part, command)).map { [.send(.own($0))] } ?? []
  }
}
