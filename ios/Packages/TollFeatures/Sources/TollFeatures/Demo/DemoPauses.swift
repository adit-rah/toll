#if DEBUG
  import Foundation
  import TollCore

  /// Each block's own pauses (D136): Study paused at 11 am, the sheet asked for Study, the sheet's
  /// chips with Late on beside the night, and the night set to none.
  extension DemoFixture {
    mutating func pauses(_ scenario: DemoScenario, now: Date) {
      let study = BlockID("study")
      switch scenario {
      case .homeDayPaused:
        // Opened two minutes ago, its regret time just over: one of Study's three spent.
        var door = Door(
          block: study, rule: Block.Pauses(), at: now.addingTimeInterval(-180))
        door.openedAt = door.waitEndsAt
        door.expiresAt = door.waitEndsAt.addingTimeInterval(
          TimeInterval(TollConfig.defaults.door.minutes * 60))
        state.door = door
        state.supplies[study, default: UnlockSupply()].spent = 1
      case .doorStudy:
        state.doorAskedAt = now
        state.doorAskedFor = study
      case .doorChoose:
        var late = Block(
          id: BlockID("late"), name: "Late", kind: .other, place: nil,
          schedule: .everyDay(
            TimeWindow(start: ClockTime(hour: 22), end: ClockTime(hour: 0, minute: 30))),
          apps: nil, appCount: 2)
        late.pauses.weekly = 2
        state.blocks.append(late)
        let calendar = Calendar.current
        state.runtime.active[late.id] = calendar.date(
          bySettingHour: 0, minute: 30, second: 0,
          of: calendar.date(byAdding: .day, value: 1, to: now) ?? now)
        state.doorAskedFor = late.id
      case .doorNoPauses:
        if let night = state.blocks.firstIndex(where: \.isSleep) {
          state.blocks[night].pauses.weekly = 0
        }
      default:
        break
      }
    }
  }
#endif
