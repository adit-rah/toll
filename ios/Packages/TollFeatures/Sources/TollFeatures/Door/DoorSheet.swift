import SwiftUI
import TollCore
import TollUI

/// The pause (D67; the spec's door, D-3, D-4, D31), a sheet over Tonight opened by the block
/// screen's "Use a pause" or a Pause on Tonight. It pauses one block, the one it was asked for,
/// with that block's own pauses, wait and minutes (D136); with more than one on, chips change
/// which. Four states, each read without words: the pause symbol and the dots, the wait's
/// countdown, the pause's countdown, and the empty dots. They crossfade (design §2.5).
struct DoorSheet: View {
  let model: AppModel
  let now: Date

  /// Choosing, waiting and open follow each other in one sheet, so they share the tallest one's
  /// height: the sheet never moves between them (design §2.5). None left only ever opens alone.
  /// The chips' row makes it taller whenever more than one block could be paused.
  static func height(_ choice: PauseChoice) -> CGFloat { choice.options.count > 1 ? 530 : 470 }

  var body: some View {
    let choice = PauseChoice(state: model.state, now: now, calendar: .current, config: model.config)
    // The stack stays while its states come and go, so it carries the crossfade and the haptic; on
    // the states themselves, which are each new, neither would ever see a change.
    ZStack {
      Group {
        if let door = model.state.door {
          switch door.phase {
          case .waiting: DoorWaiting(model: model, door: door, choice: choice, now: now)
          case .open: DoorOpen(model: model, door: door, choice: choice, now: now)
          }
        } else if let chosen = choice.chosen {
          if chosen.supply.left == 0 {
            DoorNoneLeft(model: model, choice: choice, chosen: chosen, now: now)
          } else {
            DoorChoose(model: model, choice: choice, chosen: chosen)
          }
        } else {
          DoorNoPauses(model: model)
        }
      }
      .transition(Motion.pageSwap)
    }
    .animation(Motion.movement, value: model.state.door?.phase)
    .tollHaptic(.light, trigger: model.state.door?.phase)
  }
}

/// Pause · choosing: the pause symbol, the question naming the block, the chips with more than
/// one on, the block's dots with the one it would spend dashed, its wait, and one button. No app
/// picker: a pause opens the block's apps (D67, D136).
private struct DoorChoose: View {
  let model: AppModel
  let choice: PauseChoice
  let chosen: PauseChoice.Option

  var body: some View {
    SheetPage(height: DoorSheet.height(choice), overhang: 16) {
      IconTile(.unlock, size: .sheet)
      SheetTitle(Copy.Door.question(minutes: chosen.minutes, block: chosen.spokenName))
        .padding(.top, 18)
      if choice.offersChoice(model.state) {
        BlockChoice(model: model, choice: choice, chosen: chosen).padding(.top, 14)
      }
      UnlockPips(left: chosen.supply.left, max: chosen.supply.max, spending: true)
        .padding(.top, 14)
      WaitNote(seconds: chosen.waitSeconds).padding(.top, 20)
    } actions: {
      PrimaryButton {
        model.startDoor(chosen.id)
      } label: {
        HStack(spacing: 8) {
          Image(symbol: .unlock).unredacted().accessibilityHidden(true)
          Text(Copy.Door.pauseFor(minutes: chosen.minutes))
        }
      }
      QuietButton(Copy.Door.notNow) { model.dismissDoor() }.frame(maxWidth: .infinity)
    }
  }
}

/// Pause · waiting: the wait's glyph, a big countdown over a bar that fills toward the pause, and a
/// neutral Cancel (#75). The same bar then drains while the pause is open.
private struct DoorWaiting: View {
  let model: AppModel
  let door: Door
  let choice: PauseChoice
  let now: Date

  var body: some View {
    SheetPage(height: DoorSheet.height(choice), overhang: 16) {
      Image(symbol: .wait).unredacted()
        .font(.system(size: 22, weight: .medium))
        .foregroundStyle(TollColor.label2)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
      Countdown(endsAt: door.waitEndsAt, text: { $0 }, spoken: Copy.Door.opensInSpoken)
        .tollType(
          TollType(size: 72, lineHeight: 76, weight: .semibold, style: .largeTitle, tabular: true)
        )
        .foregroundStyle(TollColor.label)
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        // The monitor starts the pause when its interval starts; this covers a late callback.
        .task(id: door.waitEndsAt) {
          try? await Task.sleep(for: .seconds(max(0, door.waitEndsAt.timeIntervalSinceNow)))
          model.send(.doorStart)
        }
      let wait = TimeInterval(door.wait(model.config))
      DoorBar(fraction: 1 - max(0, min(wait, door.waitEndsAt.timeIntervalSince(now))) / wait)
        .padding(.top, 12)
      Text(
        Copy.Door.onceWaitEnds(
          minutes: door.length(model.config), block: choice.chosen?.spokenName)
      )
      .tollType(.sheetBody, TollColor.label)
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity)
      .padding(.top, 20)
      Text(Copy.Door.leaveFreely)
        .tollType(TollType(size: 14, lineHeight: 20, weight: .regular, style: .subheadline))
        .foregroundStyle(TollColor.label2)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    } actions: {
      // Choosing already said cancelling costs nothing.
      PrimaryButton(Copy.Door.cancel, tone: .neutral) { model.cancelDoor() }
      LinkRoom()
    }
  }
}

/// Pause · open, counting down (D31): the pause symbol and "Paused", when blocking comes back, the
/// time left over a draining bar, and the regret line while it lasts (D-4); after it, a quiet line
/// over "Lock again" says the pause is spent.
private struct DoorOpen: View {
  let model: AppModel
  let door: Door
  let choice: PauseChoice
  let now: Date

  var body: some View {
    SheetPage(height: DoorSheet.height(choice), overhang: 16) {
      HStack(spacing: 8) {
        Image(symbol: .unlock).unredacted()
          .font(.system(size: 20, weight: .semibold))
          .foregroundStyle(TollColor.accent)
          .accessibilityHidden(true)
        SheetTitle(Copy.Door.isOpen)
      }
      if let expiresAt = door.expiresAt {
        Text(Copy.Door.locksAt(Copy.time(expiresAt)))
          .tollType(.body, TollColor.label2)
          .padding(.top, 4)
        // Only this block's apps; another block that's on stays (D136).
        Text(
          Copy.Door.opensUntilThen(
            choice.chosen?.spokenName, othersOn: model.state.activeBlocks.count > 1)
        )
        .tollType(.body, TollColor.label2)
        .fixedSize(horizontal: false, vertical: true)
        // On the clock (D31): the monitor ends it at this moment even with the app closed.
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Countdown(endsAt: expiresAt, text: { $0 }, spoken: Copy.Door.leftSpoken)
            .tollType(
              TollType(
                size: 56, lineHeight: 60, weight: .semibold, style: .largeTitle, tabular: true)
            )
            .foregroundStyle(TollColor.label)
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
          Text(Copy.Door.leftWord).tollType(.bar, TollColor.label2).accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 24)
        .task(id: expiresAt) {
          try? await Task.sleep(for: .seconds(max(0, expiresAt.timeIntervalSinceNow)))
          model.send(.doorEnd)
        }
        let total = TimeInterval(door.length(model.config) * 60)
        let left = max(0, min(total, expiresAt.timeIntervalSince(now)))
        // The regret window's end as a tick: lock before the bar drains past it and the pause comes
        // back (D-4, #75).
        let tick = door.regretEndsAt(model.config).flatMap { end in
          now < end ? expiresAt.timeIntervalSince(end) / total : nil
        }
        DoorBar(fraction: left / total, tick: tick).padding(.top, 16)
      }
      if let regretEnd = door.regretEndsAt(model.config), now < regretEnd {
        HStack(alignment: .top, spacing: 10) {
          Image(symbol: .keep).unredacted()
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(TollColor.accent)
            .frame(width: 18, height: 21)
            .accessibilityHidden(true)
          // A time, not a second countdown beside the big one: the bar's tick is the same moment.
          Text(Copy.Door.regretBefore(Copy.time(regretEnd)))
            .tollType(.body, TollColor.label)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, TollSpacing.noteCardVertical)
        .padding(.horizontal, TollSpacing.cardPadding)
        .background(
          TollColor.accentSoft,
          in: RoundedRectangle(cornerRadius: TollRadius.card, style: .continuous)
        )
        .padding(.top, 20)
        // Design §2.5: it fades out over 200 ms when its time is up, on the clock's tick, which
        // carries no animation of its own.
        .transition(.opacity.animation(Motion.stateChange))
      }
    } actions: {
      if let regretEnd = door.regretEndsAt(model.config), now >= regretEnd {
        Footnote(Copy.Door.pauseUsed, alignment: .center).padding(.bottom, 10)
          .transition(.opacity.animation(Motion.stateChange))
      }
      PrimaryButton {
        model.lockDoor()
      } label: {
        HStack(spacing: 8) {
          Image(symbol: .blocked).unredacted().accessibilityHidden(true)
          Text(Copy.Door.lockAgain)
        }
      }
      LinkRoom()
    }
  }
}
