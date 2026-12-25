#if os(iOS)
  @preconcurrency import FamilyControls
  import PhoneTestSharedDevice
  import SwiftUI

  /// Screen Time access and which apps the tests lock. Nothing of Screen Time's is built until the
  /// button is tapped.
  struct AppChoice: View {
    let model: TestModel
    @State private var choosing = false

    var body: some View {
      Section {
        Button("Choose apps to lock") {
          Task {
            do {
              try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
              choosing = true
            } catch {
              model.said = "Screen Time access didn't work: run this from Xcode on a paid account."
            }
          }
        }
        .sheet(isPresented: $choosing) { ChoiceSheet() }
      } footer: {
        Text("Pick apps you don't need, and none another app is locking.")
      }
    }
  }

  private struct ChoiceSheet: View {
    @State private var selection = TestLock.selection
    @Environment(\.dismiss) private var dismiss

    var body: some View {
      NavigationStack {
        FamilyActivityPicker(selection: $selection)
          .toolbar { Button("Done") { dismiss() } }
      }
      .onChange(of: selection) { _, chosen in TestLock.selection = chosen }
    }
  }
#endif
