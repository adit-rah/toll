#if DEBUG
  import SwiftUI
  import TollCore
  import TollData
  import TollScreenTime

  struct DemoSetup: View {
    @State private var model: SetupModel

    init(app: AppModel, path: [SetupModel.Step]) {
      let model = SetupModel(app: app, path: path)
      DemoScenario.current?.prepare(model.draft)
      model.buyPage = DemoScenario.current?.welcomeBuyPage
      if let days = DemoScenario.current?.trialStartedDaysAgo {
        model.trialStart = Calendar.current.date(byAdding: .day, value: -days, to: Date())
      }
      _model = State(initialValue: model)
    }

    var body: some View {
      SetupFlowContent(model: model)
        .task {
          let scenario = DemoScenario.current
          ScreenTimeAuthorization.simulated = scenario?.screenTime
          LocationAccess.simulated = scenario?.location
          model.app.readPermissions()
        }
    }
  }

  /// The set-home sheet with home placed in London: the simulator has no one to answer the prompt.
  struct DemoSetHome: View {
    @State private var model: SetHomeModel

    init(app: AppModel, path: [SetHomeModel.Step]) {
      let model = SetHomeModel(app: app, path: path)
      model.placesHome = false
      if !model.mapBlocked, !model.asksFirst {
        model.home = Place(
          name: Copy.Setup.homeName, latitude: 51.5246, longitude: -0.0786, radiusMeters: 150)
      }
      _model = State(initialValue: model)
    }

    var body: some View {
      SetHomeFlowContent(model: model)
    }
  }
#endif
