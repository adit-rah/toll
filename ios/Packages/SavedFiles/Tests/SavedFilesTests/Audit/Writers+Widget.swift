extension Writer {
  static let widgetWriters: [Writer] = [
    // Hands iPhone the widget to draw ahead. It writes no file.
    Writer(
      "Packages/Widgets/Sources/WidgetsDevice/EveningWidget.swift", 1, ["widget/evening"]),
  ]
}
