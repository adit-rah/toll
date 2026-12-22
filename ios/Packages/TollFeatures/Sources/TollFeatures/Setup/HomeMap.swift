import MapKit
import SwiftUI
import TollCore
import TollUI

/// Home on the map: the circle and its pin, centred on home whenever it moves or changes size.
/// Shared by setup's home step and "Only when I'm home" (D153). While moving, the map pans under
/// the circle and home follows its centre.
struct HomeMap: View {
  let model: SetHomeModel
  var height: CGFloat = 280
  @State private var camera = MapCameraPosition.userLocation(fallback: .automatic)

  var body: some View {
    Map(position: $camera, interactionModes: model.moving ? [.pan, .zoom] : []) {
      if let home = model.home {
        let center = CLLocationCoordinate2D(latitude: home.latitude, longitude: home.longitude)
        MapCircle(center: center, radius: home.radiusMeters)
          .foregroundStyle(TollColor.accentSoft)
          .stroke(TollColor.accent, lineWidth: 2)
        Annotation(Copy.Setup.mapPin, coordinate: center, anchor: .center) {
          VStack(spacing: 9) {
            Circle()
              .fill(TollColor.accent)
              .stroke(TollColor.bg, lineWidth: 3)
              .frame(width: 18, height: 18)
            Text(Copy.Setup.mapPin)
              .tollType(TollType(size: 12, lineHeight: 16, weight: .semibold, style: .caption))
              .foregroundStyle(TollColor.label)
              .padding(.horizontal, 10)
              .frame(height: 26)
              .background(TollColor.bg, in: Capsule())
          }
          .offset(y: 17.5)
        }
      }
    }
    .onMapCameraChange(frequency: .onEnd) { context in
      guard model.moving else { return }
      model.moveHome(
        latitude: context.region.center.latitude, longitude: context.region.center.longitude)
    }
    .frame(height: height)
    .clipShape(RoundedRectangle(cornerRadius: TollRadius.card, style: .continuous))
    .accessibilityElement()
    .accessibilityLabel(Copy.Setup.mapLabel)
    .onChange(of: model.home?.id) { center(on: model.home) }
    .onChange(of: model.home?.radiusMeters) { center(on: model.home) }
    // A home already set opens on its circle, not on wherever the phone is.
    .onAppear { center(on: model.home) }
  }

  private func center(on home: Place?) {
    guard let home else { return }
    camera = .region(
      MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: home.latitude, longitude: home.longitude),
        latitudinalMeters: home.radiusMeters * 6, longitudinalMeters: home.radiusMeters * 6))
  }
}

/// Home's size (D153): the config's choices as three chips, the chosen one filled, ticked and read
/// as selected, never colour alone. Side by side, stacked at accessibility sizes; drawn only once
/// home is on the map, since there's nothing to size before.
struct HomeSizes: View {
  let model: SetHomeModel

  private var choices: [(name: String, meters: Double)] {
    Array(zip(Copy.Setup.homeSizes, model.app.config.home.radiusChoices))
  }

  var body: some View {
    if model.home != nil { chips }
  }

  private var chips: some View {
    AdaptiveStack(spacing: 8) {
      ForEach(choices, id: \.meters) { choice in
        let chosen = model.home?.radiusMeters == choice.meters
        Button {
          model.resize(choice.meters)
        } label: {
          HStack(spacing: 6) {
            Image(symbol: .done).unredacted()
              .tollGlyph(12, weight: .bold)
              .opacity(chosen ? 1 : 0)
              .accessibilityHidden(true)
            Text(choice.name)
          }
          .tollType(.trailing, chosen ? TollColor.onAccentFill : TollColor.label2)
          .frame(maxWidth: .infinity, minHeight: TollSpacing.minTapTarget)
          .background(
            chosen ? TollColor.accentFill : TollColor.surface,
            in: RoundedRectangle(cornerRadius: TollRadius.chip, style: .continuous)
          )
          .overlay(
            RoundedRectangle(cornerRadius: TollRadius.chip, style: .continuous)
              .strokeBorder(chosen ? TollColor.accentFillEdge : .clear))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(choice.name)
        .accessibilityAddTraits(chosen ? .isSelected : [])
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel(Copy.Setup.homeSize)
    .disabled(model.moving)
    .tollHaptic(.selection, trigger: model.home?.radiusMeters)
  }
}

extension SetHomeModel {
  /// What home's circle covers, by its size (D153).
  var covers: String {
    let covers = Copy.Setup.homeCovers
    let index = home.flatMap { app.config.home.radiusChoices.firstIndex(of: $0.radiusMeters) }
    guard home != nil else { return Copy.Setup.coversBuilding }
    return index.flatMap { $0 < covers.count ? covers[$0] : nil } ?? Copy.Setup.homeCoversOther
  }
}

/// Under the map: where home is, what its circle covers, and Move, which lets the map be dragged
/// under the circle.
struct HomeRow: View {
  let model: SetHomeModel

  var body: some View {
    Card {
      CardRow(
        Copy.Setup.currentLocation,
        detail: model.moving ? Copy.Setup.movingDetail : model.covers,
        size: .place
      ) {
        IconTile(.location)
      } trailing: {
        Button(model.moving ? Copy.Setup.done : Copy.Setup.move) { model.moving.toggle() }
          .tollType(.link, TollColor.accent)
          .frame(minWidth: TollSpacing.minTapTarget, minHeight: TollSpacing.minTapTarget)
          .disabled(model.home == nil)
      }
    }
  }
}
