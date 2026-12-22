import SwiftUI
import TollCore
import TollUI

/// The Dawn screen (D123), full screen with the status bar and home indicator hidden. Dark: black,
/// nothing drawn, nothing moving. A tap shows the time, when dawn starts and how long apps stay
/// locked, dimly, for 10 seconds, with Hold to leave; while VoiceOver runs they stay until it's off
/// (D139), since a timed line can go before it's been read. The rise is drawn from the clock every
/// `stepSeconds`; the morning is full warm light with the time and Done. VoiceOver reads it all as
/// one element, with Leave dawn as an action that asks first.
struct DawnView: View {
  let session: DawnSession
  /// While the night's block is on: "Apps locked until 7:15 am".
  var lockedUntil: Date?
  @State private var confirming = false
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

  var body: some View {
    ZStack {
      background
      Color.clear
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(Motion.stateChange) { session.tap() } }
        .accessibilityElement()
        .accessibilityLabel(spoken)
        .accessibilityHint(Copy.Dawn.tapHint)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { session.tap() }
        .accessibilityAction(named: Copy.Dawn.leave) { confirming = true }
      if session.phase == .morning && session.stopped == nil {
        DawnMorning(time: session.minute) { session.done() }
          .upright(session.upright)
      } else if session.shownUntil != nil {
        DawnInfo(session: session, lockedUntil: lockedUntil)
          .upright(session.upright)
          .transition(
            .asymmetric(
              insertion: .opacity.animation(Motion.stateChange),
              removal: .opacity.animation(Motion.firstAppearance)))
      }
    }
    .statusBarHidden(true)
    .persistentSystemOverlays(.hidden)
    .alert(Copy.Dawn.leaveQuestion, isPresented: $confirming) {
      Button(Copy.Dawn.leaveConfirm, role: .destructive) { session.leave() }
      Button(Copy.Dawn.stay, role: .cancel) {}
    } message: {
      Text(Copy.Dawn.leaveDetail)
    }
    .task(id: WordsTimer(until: session.shownUntil, voiceOver: voiceOver)) {
      guard let until = session.shownUntil, !voiceOver else { return }
      try? await Task.sleep(for: .seconds(max(0, until.timeIntervalSince(session.clock()))))
      guard !Task.isCancelled, session.shownUntil == until else { return }
      withAnimation(Motion.firstAppearance) { session.hide() }
    }
    .onChange(of: scenePhase) { _, phase in
      switch phase {
      case .active: session.active()
      case .inactive: session.inactive()
      case .background: session.background()
      @unknown default: break
      }
    }
  }

  /// Only the rise and the morning draw anything, and only the rise redraws: every
  /// `stepSeconds`, in steps too small to see.
  @ViewBuilder private var background: some View {
    switch (session.phase, session.stopped) {
    case (.rising, nil):
      TimelineView(.periodic(from: .now, by: Double(session.config.stepSeconds))) { _ in
        DawnGlow(light: session.light(at: session.clock()))
      }
    case (.morning, nil), (.over, nil):
      DawnGlow(light: session.light(at: session.clock()))
    default:
      DawnColor.night.ignoresSafeArea()
    }
  }

  private var spoken: String {
    let state =
      switch session.phase {
      case .dark: Copy.Dawn.spokenDark
      case .rising: Copy.Dawn.spokenRising
      case .morning, .over: Copy.Dawn.spokenMorning
      }
    let lines = [
      session.stopped.map(Copy.Dawn.stoppedNow) ?? state, Copy.time(session.minute),
      Copy.Dawn.dawnAt(Copy.time(session.night.dawn)),
      lockedUntil.map { Copy.Dawn.lockedUntil(Copy.time($0)) },
    ]
    return lines.compactMap { $0 }.joined(separator: ". ")
  }
}

/// What the tapped words' timer waits on: a new tap, or VoiceOver going off, starts it again.
private struct WordsTimer: Equatable {
  let until: Date?
  let voiceOver: Bool
}

/// The morning: full warm light, the time and Done.
private struct DawnMorning: View {
  let time: Date
  let done: () -> Void

  var body: some View {
    VStack(spacing: 28) {
      HeroTime(time, color: DawnColor.ink, suffixColor: DawnColor.ink)
      Button(action: done) {
        Text(Copy.Dawn.done)
          .tollType(.button, DawnColor.ink)
          .padding(.horizontal, 28)
          .frame(minHeight: 54)
          .background(DawnColor.ink.opacity(0.08), in: Capsule())
          .overlay(Capsule().strokeBorder(DawnColor.ink.opacity(0.32), lineWidth: 1.25))
          .contentShape(Capsule())
      }
      .buttonStyle(.tollPressable)
    }
    .padding(.horizontal, 24)
  }
}

extension View {
  /// Dawn's words turned upright for how the phone stands (#207): on its side they're laid out in
  /// the screen's height, then turned a quarter. A new stand takes effect at once; design §2.5 has
  /// no motion for it.
  func upright(_ turn: DawnUpright) -> some View {
    GeometryReader { proxy in
      let room =
        turn.sideways ? CGSize(width: proxy.size.height, height: proxy.size.width) : proxy.size
      self
        .frame(width: room.width, height: room.height)
        .rotationEffect(.degrees(turn.degrees))
        .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        .animation(nil, value: turn)
    }
  }
}
