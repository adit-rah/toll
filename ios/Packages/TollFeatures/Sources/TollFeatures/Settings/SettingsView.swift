import SwiftUI
import TollCore
import TollData
import TollScreenTime
import TollUI

/// Settings (the canvas's Settings), pushed from Home: is everything working, the app, help, and the
/// log while we test. Three cards of plain rows at the board's heights.
struct SettingsView: View {
  let model: AppModel
  var openPurchase: () -> Void = {}
  @State private var explaining = false
  /// Sleep help's sheet (D134).
  @State private var helping = false
  /// A restore that found nothing, or got no answer (#201): its sheet is up.
  @State var restoreAnswer: RestoreOutcome?
  @State var restoring = false
  /// Restored on this visit: the row stays to say so, naming what was found (D163).
  @State var restored: StoreProduct?
  /// "Only when I'm home" (D68): the same flow as Tonight's card, here for good.
  @State private var settingHome = false
  /// What stays open at night (D140).
  @State private var showingOpen = false
  /// The activity log's row: never in the App Store's build (#208).
  @State private var testing = false
  @AppStorage(Appearance.key) private var appearance = Appearance.standard

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        ScreenTitle(Copy.Settings.title, kind: .pushed)
        SettingsSection(Copy.Settings.working, top: 16) {
          Card {
            // Each permission row says what it's for (D140).
            if model.screenTime == .approved {
              SettingsRow(
                Copy.Settings.screenTime, detail: Copy.Settings.screenTimeFor, symbol: .screenTime
              ) {
                PermissionState(text: screenTime.0, tone: screenTime.1)
              }
            } else {
              // Off is the one setting that stops everything, so it's a button (#45).
              Button {
                Task { await model.turnOnScreenTime() }
              } label: {
                SettingsRow(
                  Copy.Settings.screenTime, detail: Copy.Settings.screenTimeFor,
                  symbol: .screenTime
                ) {
                  HStack(spacing: 8) {
                    PermissionState(text: screenTime.0, tone: screenTime.1)
                    // As Tonight's note says it: an action that may leave for iOS Settings.
                    HStack(spacing: 6) {
                      Text(Copy.Home.turnOn)
                      Image(symbol: .openSettings).unredacted()
                        .font(.system(size: 13, weight: .semibold))
                        .accessibilityHidden(true)
                    }
                    .tollType(.action, TollColor.accent)
                  }
                }
              }
              .buttonStyle(.plain)
            }
            locationRow
            // Only reported: iOS never says whether reading was allowed (D133), and Health's own
            // app is where it's changed.
            SettingsRow(Copy.Settings.health, detail: Copy.Settings.healthFor, symbol: .health) {
              // Off is a choice, not something working with less: plain words, no warning glyph.
              if model.state.health {
                PermissionState(text: Copy.Settings.on, tone: .good)
              } else {
                Text(Copy.Settings.off).tollType(.action, TollColor.label2)
              }
            }
            Button {
              settingHome = true
            } label: {
              SettingsRow(
                Copy.Settings.onlyAtHome, detail: onlyAtHome, glyph: true,
                symbol: model.state.homeIsSet ? .home : .anywhere
              ) { Chevron() }
            }
            .buttonStyle(.plain)
            SleepRow(model: model)
            HeadsUpRow(model: model)
            DawnRow(model: model)
            SettingsRow(Copy.Settings.lastNight, detail: lastNight, symbol: .blocked)
          }
        }
        SettingsSection(Copy.Settings.app) {
          Card {
            // Not a row at all when hidden, so the card draws no hairline for it (D141).
            if model.turnOffRow != .hidden { TurnOffRow(model: model) }
            AppearanceRow(selection: $appearance)
            planRows(model.plan(now: model.now))
            // Not a row until the Keychain answers, so the card draws no hairline for it (D147).
            if model.keepsNights != nil { KeepNightsRow(model: model) }
            restoreRow
          }
        }
        SettingsSection(Copy.Settings.help) {
          Card {
            Button {
              showingOpen = true
            } label: {
              SettingsRow(
                Copy.Settings.staysOpen, detail: StaysOpen(state: model.state).detail, glyph: true,
                symbol: .open
              ) { Chevron() }
            }
            .buttonStyle(.plain)
            Button {
              explaining = true
            } label: {
              SettingsRow(Copy.Settings.howItWorks, glyph: true, symbol: .howItWorks) { Chevron() }
            }
            .buttonStyle(.plain)
            Button {
              helping = true
            } label: {
              SettingsRow(Copy.Settings.sleepHelp, glyph: true, symbol: .sleepHelp) { Chevron() }
            }
            .buttonStyle(.plain)
            // Rows that leave the app say so with the glyph; a row with nowhere to go isn't shown.
            if let privacy = AppLinks.privacy {
              Link(destination: privacy) {
                SettingsRow(
                  Copy.Settings.privacy, detail: Copy.Settings.privacyLine, glyph: true,
                  symbol: .privacy
                ) {
                  LeavesApp()
                }
              }
              .buttonStyle(.plain)
            }
            if let address = AppLinks.supportAddress, let support = AppLinks.support {
              Link(destination: support) {
                SettingsRow(
                  Copy.Settings.contact, detail: address, glyph: true, symbol: .contact
                ) { LeavesApp() }
              }
              .buttonStyle(.plain)
            }
            if testing {
              NavigationLink(value: HomeRoute.log) {
                SettingsRow(
                  Copy.Settings.log, detail: Copy.Settings.testingOnly, glyph: true, symbol: .log
                ) {
                  Chevron()
                }
              }
              .buttonStyle(.plain)
            }
          }
        }
        Text(Copy.Settings.versionLine(AppLinks.version))
          .tollType(.detail, TollColor.label2)
          .frame(maxWidth: .infinity)
          .padding(.top, 20)
      }
      .tollGutter()
      .padding(.bottom, 44)
    }
    .tollPaperCanvas()
    .tollPushed(Copy.Settings.title)
    .task { testing = await StoreEnvironment.isTesting() }
    .sheet(isPresented: $explaining) {
      HowItWorks(
        config: model.config,
        nightPauses: model.state.sleepBlock?.pauseRule(model.config.lock).weekly)
    }
    .sheet(isPresented: $helping) { HelpSheet.sleepHelp }
    .sheet(isPresented: $showingOpen) { StaysOpenSheet(open: StaysOpen(state: model.state)) }
    .sheet(
      isPresented: Binding(get: { restoreAnswer != nil }, set: { if !$0 { restoreAnswer = nil } })
    ) {
      if let restoreAnswer {
        RestoreSheet(outcome: restoreAnswer, restore: { await model.restore() }) {
          restored = model.state.trial.purchased ? .legacy : .monthly
        }
      }
    }
    .sheet(isPresented: $settingHome) { SetHomeFlow(app: model) { settingHome = false } }
  }

  /// With home set and location short of Always, location is why home doesn't work, so the row
  /// opens iOS Settings (the audit); otherwise it only reports.
  @ViewBuilder private var locationRow: some View {
    if model.state.homeIsSet, model.location != .always {
      Button(action: openSystemSettings) {
        SettingsRow(
          Copy.Settings.location, detail: Copy.Settings.locationFor, symbol: .location
        ) {
          HStack(spacing: 8) {
            PermissionState(text: location.0, tone: location.1)
            LeavesApp()
          }
        }
      }
      .buttonStyle(.plain)
    } else {
      SettingsRow(Copy.Settings.location, detail: Copy.Settings.locationFor, symbol: .location) {
        PermissionState(text: location.0, tone: location.1)
      }
    }
  }

  /// "On", or when a change made during the night applies (B-3).
  private var onlyAtHome: String {
    let on = model.state.homeIsSet
    if let at = model.state.homeChangeAt { return Copy.Settings.onlyAtHomeFrom(on, Copy.time(at)) }
    return on ? Copy.Settings.onlyAtHomeOn : Copy.Settings.onlyAtHomeOff
  }

  private var screenTime: (String, PermissionState.Tone) {
    model.screenTime == .approved ? (Copy.Settings.on, .good) : (Copy.Settings.off, .bad)
  }

  private var location: (String, PermissionState.Tone) {
    switch model.location {
    case .always: (Copy.Settings.always, .good)
    case .whileUsing: (Copy.Settings.whileUsing, .neutral)
    case .approximate: (Copy.Settings.approximate, .neutral)
    case .denied, .notDetermined: (Copy.Settings.off, .neutral)
    }
  }

  private var lastNight: String {
    guard
      let night = PastNight.latest(
        history: model.history, state: model.state, log: model.log, now: model.now,
        calendar: .current),
      let start = night.start, let end = night.end
    else { return Copy.Settings.notYet }
    return Copy.Settings.lastNightSpan(
      day: Copy.shortWeekday(night.night), Copy.time(start), Copy.time(end))
  }
}

/// A row that leaves the app for somewhere else (design §2.6).
private struct LeavesApp: View {
  var body: some View {
    Image(symbol: .openSettings).unredacted()
      .font(.system(size: 13, weight: .semibold))
      .foregroundStyle(TollColor.label3)
      .accessibilityHidden(true)
  }
}
