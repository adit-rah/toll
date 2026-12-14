#if DEBUG
  import SwiftUI
  import TollCore
  import TollUI

  struct ShapesMock: View {
    @State private var pick = 0
    @State private var appearance = Appearance.dark
    @State private var time = Date(timeIntervalSince1970: 1_765_000_000)

    var body: some View {
      ScrollView {
        VStack(alignment: .leading, spacing: 10) {
          label("Apple: inset grouped section · Dusk: card 18")
          List {
            Section {
              Text("Apple row")
              Text("Apple row")
            }
          }
          .listStyle(.insetGrouped)
          .scrollDisabled(true)
          .scrollContentBackground(.hidden)
          .frame(height: 118)
          .padding(.horizontal, -20)
          .padding(.vertical, -30)
          Card {
            CardRow("Dusk row") { IconTile(.sleep) }
            CardRow("Dusk row") { IconTile(.sun, accent: false) }
          }
          label("Apple segmented · Dusk appearance")
          Picker("", selection: $pick) {
            Text("Week").tag(0)
            Text("Month").tag(1)
            Text("All").tag(2)
          }
          .pickerStyle(.segmented)
          HStack {
            AppearancePicker(selection: $appearance)
            Spacer()
            DatePicker("", selection: $time, displayedComponents: .hourAndMinute).labelsHidden()
          }
          label("Apple .glassProminent XL · .borderedProminent XL")
          Button {
          } label: {
            Text("Glass prominent").frame(maxWidth: .infinity)
          }
          .buttonStyle(.glassProminent).controlSize(.extraLarge)
          Button {
          } label: {
            Text("Bordered prominent").frame(maxWidth: .infinity)
          }
          .buttonStyle(.borderedProminent).controlSize(.extraLarge)
          Button {
          } label: {
            Text("Bordered prominent, large").frame(maxWidth: .infinity)
          }
          .buttonStyle(.borderedProminent).controlSize(.large)
          label("Dusk: 54 pt, 16 corners · capsule")
          Text("Keep it")
            .tollType(.button, TollColor.onAccent)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(
              TollColor.accent, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
          Text("Keep it")
            .tollType(.button, TollColor.onAccent)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(TollColor.accent, in: Capsule())
        }
        .tollGutter()
        .padding(.top, 8)
      }
      .tint(TollColor.accent)
      .background(TollColor.bg)
    }

    private func label(_ text: String) -> some View {
      Text(text).font(.caption).foregroundStyle(TollColor.label2).padding(.top, 6)
    }
  }
#endif
