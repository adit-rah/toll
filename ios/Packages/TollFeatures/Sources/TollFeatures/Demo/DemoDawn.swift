#if DEBUG
  import SwiftUI
  import TollCore
  import TollData
  import TollUI

  /// Dawn's scenarios (D123, docs/renders.md): which show Dawn on, the night or the rise, the start
  /// sheet's battery, and the Dawn screen itself.
  extension DemoScenario {
    static let dawnScreens: [DemoScenario] = [
      .dawnDark, .dawnTapped, .dawnRise10, .dawnRise20, .dawnRise20Tapped, .dawnMorning,
      .dawnTappedSide, .dawnMorningSide,
    ]

    var dawnScreen: Bool { Self.dawnScreens.contains(self) }
    var dawnSheet: Bool { [.dawnStart, .dawnStartUnplugged, .dawnStartLow].contains(self) }
    /// On a stand with its top to the left (#207): the render shows the words a quarter turned.
    var dawnSide: Bool { self == .dawnTappedSide || self == .dawnMorningSide }

    /// 11:40 pm with the night locked, as `home-blocked`.
    var dawnNightScene: Bool {
      dawnSheet || [.homeBlockedDawn, .dawnDark, .dawnTapped, .dawnTappedSide].contains(self)
    }

    /// Ten and twenty minutes into the rise, and five minutes after the night's end at 7:00.
    var dawnTime: (hour: Int, minute: Int)? {
      switch self {
      case .dawnRise10: (6, 40)
      case .dawnRise20, .dawnRise20Tapped: (6, 50)
      case .dawnMorning, .dawnMorningSide: (7, 5)
      default: nil
      }
    }

    /// Dawn turned on: every one of its scenarios but the offer.
    var dawnOn: Bool {
      rawValue.hasPrefix("dawn-")
        || [
          .homeDawnOn, .homeBlockedDawn, .homeBeforeBedDawn, .homeMorningDawnStopped,
          .settingsDawn, .settingsDawnLCD,
        ]
        .contains(self)
    }

    /// The battery the start sheet reads; every other demo is on a charger.
    var dawnPower: DawnPower {
      switch self {
      case .dawnStartUnplugged: DawnPower(level: 0.64, charging: false)
      case .dawnStartLow: DawnPower(level: 0.32, charging: false)
      default: DawnPower(level: 0.8, charging: true)
      }
    }

    /// The phone: an LCD iPhone SE for its scenario, else one whose black is dark, whatever the
    /// simulator is, so the smallest phone's renders still show Dawn.
    var dawnModel: String { self == .settingsDawnLCD ? "iPhone12,8" : "demo" }

    /// See it held eight seconds in: about half way up.
    var dawnPreviewAt: TimeInterval? { self == .dawnPreview ? 8 : nil }
  }

  extension DemoFixture {
    /// Dawn on, its reminder in Settings, last night's run stopped at 2:14 am, and the rise's
    /// night locked until 7:15 am.
    mutating func dawn(_ scenario: DemoScenario, now: Date) {
      let calendar = Calendar.current
      state.dawn.on = scenario.dawnOn
      state.dawn.reminder = [.settingsDawn, .settingsDawnLCD, .dawnPreview].contains(scenario)
      if scenario == .homeMorningDawnStopped,
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
        let started = calendar.date(bySettingHour: 23, minute: 0, second: 0, of: yesterday),
        let stopped = calendar.date(bySettingHour: 2, minute: 14, second: 0, of: now)
      {
        state.dawn.run = DawnRun(
          night: calendar.startOfDay(for: yesterday), started: started, stop: .closed,
          stoppedAt: stopped)
      }
      if scenario.dawnTime != nil,
        let night = DawnRules.night(state, now: now, calendar: calendar)
      {
        state.runtime.active[BlockID("sleep")] = night.lockEnd
      }
    }
  }

  /// The Dawn screen, held at the scenario's minute: nothing touches the screen or the battery.
  struct DemoDawnScreen: View {
    let app: AppModel
    let scenario: DemoScenario
    @State private var session: DawnSession?

    var body: some View {
      let now = DemoClock.now(for: scenario)
      let fixture = DemoFixture(scenario: scenario, now: now)
      Group {
        if let session {
          DawnView(
            session: session,
            lockedUntil: fixture.state.sleepBlock.flatMap { fixture.state.runtime.active[$0.id] })
        } else {
          DawnColor.night.ignoresSafeArea()
        }
      }
      .onAppear {
        guard session == nil,
          let night = DawnRules.night(fixture.state, now: now, calendar: .current)
        else { return }
        let held = DawnSession(night: night, config: app.config.dawn, device: nil, clock: { now }) {
          _ in
        }
        if [.dawnTapped, .dawnTappedSide, .dawnRise20Tapped].contains(scenario) {
          held.shownUntil = now.addingTimeInterval(3600)
        }
        if scenario.dawnSide { held.upright = DawnUpright.portrait.next(.topLeft) }
        session = held
      }
    }
  }
#endif
