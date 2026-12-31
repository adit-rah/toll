#if canImport(SwiftUI)
  import Look
  import Pages
  import SwiftUI
  import Words

  #if canImport(UIKit)
    import UIKit

    /// iPhone's own tab bar, by itself. It shows the tab the stage is on, and a tap asks the stage.
    struct TabBar: UIViewRepresentable {
      let current: Page.Tab
      let palette: Palette
      let show: (Page.Tab) -> Void

      func makeCoordinator() -> Asks { Asks(self) }

      func makeUIView(context: UIViewRepresentableContext<TabBar>) -> SolidTabs {
        let view = SolidTabs()
        view.bar.delegate = context.coordinator
        return view
      }

      func updateUIView(_ view: SolidTabs, context: UIViewRepresentableContext<TabBar>) {
        context.coordinator.tabs = self
        view.paint(palette)
        view.choose(current)
      }

      @MainActor final class Asks: NSObject, UITabBarDelegate {
        var tabs: TabBar

        init(_ tabs: TabBar) { self.tabs = tabs }

        func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
          guard Page.Tab.allCases.indices.contains(item.tag) else { return }
          tabs.show(Page.Tab.allCases[item.tag])
          // The bar has chosen it already. Where the stage stayed, so does the bar.
          Task { [weak tabBar] in
            let now = Page.Tab.allCases.firstIndex(of: tabs.current)
            guard let tabBar, let now, tabBar.selectedItem?.tag != now else { return }
            tabBar.selectedItem = tabBar.items?[now]
          }
        }
      }
    }

    /// The bar on a ground of its own, so that nothing under it shows through its words.
    final class SolidTabs: UIView {
      let bar = UITabBar()
      private var painted: Palette?

      init() {
        super.init(frame: .zero)
        let shared = SharedWords()
        let names = [shared.tonight, shared.sleep, shared.friends, shared.settings]
        bar.items = zip(Page.Tab.allCases, names).enumerated().map { index, tab in
          let item = UITabBarItem(title: tab.1.text, image: Self.sign(tab.0), tag: index)
          item.accessibilityLabel = tab.1.voice
          return item
        }
        bar.itemPositioning = .fill
        layer.cornerRadius = Metrics.Tabs.height / 2
        layer.cornerCurve = .continuous
        addSubview(bar)
      }

      required init?(coder: NSCoder) { nil }

      override func layoutSubviews() {
        super.layoutSubviews()
        bar.frame = bounds
      }

      func choose(_ tab: Page.Tab) {
        guard let index = Page.Tab.allCases.firstIndex(of: tab), let item = bar.items?[index],
          bar.selectedItem !== item
        else { return }
        bar.selectedItem = item
      }

      func paint(_ palette: Palette) {
        guard palette != painted else { return }
        painted = palette
        backgroundColor = UIColor(palette.bar.color)
        let look = UITabBarAppearance()
        look.configureWithOpaqueBackground()
        look.backgroundColor = UIColor(palette.bar.color)
        look.shadowColor = .clear
        look.selectionIndicatorTintColor = UIColor(palette.block.color)
        for layout in [
          look.stackedLayoutAppearance, look.inlineLayoutAppearance,
          look.compactInlineLayoutAppearance,
        ] {
          paint(layout.normal, UIColor(palette.secondText.color))
          paint(layout.selected, UIColor(palette.text.color))
        }
        bar.standardAppearance = look
        bar.scrollEdgeAppearance = look
        bar.tintColor = UIColor(palette.text.color)
        bar.unselectedItemTintColor = UIColor(palette.secondText.color)
      }

      private func paint(_ item: UITabBarItemStateAppearance, _ color: UIColor) {
        item.iconColor = color
        item.titleTextAttributes = [.foregroundColor: color, .font: Self.letters]
      }

      private static var letters: UIFont {
        LookFonts.register()
        let style = TypeStyle.tab
        return UIFont(
          name: style.face(boldText: UIAccessibility.isBoldTextEnabled), size: style.size)
          ?? .systemFont(ofSize: style.size, weight: .semibold)
      }

      private static func sign(_ tab: Page.Tab) -> UIImage {
        let size = CGSize(width: TabSign.side, height: TabSign.side)
        return UIGraphicsImageRenderer(size: size).image { _ in
          let path = UIBezierPath(cgPath: TabSign.path(tab).cgPath)
          path.lineWidth = TabSign.line
          path.lineCapStyle = .round
          path.lineJoinStyle = .round
          path.stroke()
        }
        .withRenderingMode(.alwaysTemplate)
      }
    }
  #else
    struct TabBar: View {
      let current: Page.Tab
      let palette: Palette
      let show: (Page.Tab) -> Void

      var body: some View { Color.clear }
    }
  #endif
#endif
