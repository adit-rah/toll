#if os(iOS)
  @preconcurrency import FamilyControls
  import PhoneTestSharedDevice
  import SwiftUI

  /// Screen Time access and which apps the tests lock.
  struct AppChoice: View {
    let model: TestModel
    @State private var choosing = false
    @State private var selection = TestLock.selection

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
        .familyActivityPicker(isPresented: $choosing, selection: $selection)
        .onChange(of: selection) { _, chosen in TestLock.selection = chosen }
      } footer: {
        Text("Pick apps you don't need, and none another app is locking.")
      }
    }
  }
#endif
