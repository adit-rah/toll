#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI

  /// It opens something.
  struct Arrow: View {
    var body: some View {
      Image(systemName: "chevron.right").imageScale(.small).fontWeight(.semibold)
        .accessibilityHidden(true)
    }
  }

  /// What's chosen, so it never rests on a line or a color alone. The tick is always there, and fades.
  struct Tick: View {
    enum Holder: String { case square, circle }
    let on: Bool
    var holder: Holder?

    var body: some View {
      ZStack {
        if let holder { Image(systemName: holder.rawValue) }
        Image(systemName: holder.map { "checkmark.\($0.rawValue).fill" } ?? "checkmark")
          .fontWeight(holder == nil ? .bold : nil)
          .opacity(on ? 1 : 0)
      }
      .imageScale(holder == nil ? .medium : .large)
      .accessibilityHidden(true)
    }
  }

  /// On is a white track with a tick in its knob, so it never rests on color. The knob holds its tick
  /// and has one place, by whether it's on.
  struct Switch: ToggleStyle {
    let context: Context

    func makeBody(configuration: Configuration) -> some View {
      let on = configuration.isOn
      Button {
        configuration.isOn.toggle()
      } label: {
        HStack(spacing: Metrics.Row.between) {
          configuration.label
          Capsule()
            .fill(on ? context.ink : context.palette.cardLine.color)
            .overlay(alignment: on ? .trailing : .leading) {
              Circle()
                .fill(on ? context.behind : context.ink)
                .overlay {
                  Tick(on: on).font(.system(size: Metrics.Switch.tick)).foregroundStyle(context.ink)
                }
                .padding(Metrics.Switch.aroundKnob)
            }
            .frame(width: Metrics.Switch.width, height: Metrics.Switch.height)
            .fades(on, context)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(Pressed())
      // To VoiceOver it's iPhone's own switch.
      .accessibilityRepresentation {
        Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch)
      }
    }
  }

  extension View {
    /// Moves, comes and goes as one piece on a page that stays.
    func onePiece(_ context: Context) -> some View {
      geometryGroup().transition(context.slides ? .opacity : .fading(StageNumbers.rearranges))
    }

    /// Where nothing may slide, a mark that has another place fades from the one to the other.
    func fades(_ place: some Hashable, _ context: Context) -> some View {
      id(context.slides ? nil : AnyHashable(place)).transition(.fading(StageNumbers.turns))
    }
  }

  extension AnyTransition {
    fileprivate static func fading(_ seconds: Double) -> AnyTransition {
      .opacity.animation(.easeInOut(duration: seconds))
    }
  }
#endif
