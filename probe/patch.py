"""Puts the counting clocks into a checkout: `earlier` into v0.3.8's two, `now` into the new app."""
import pathlib, sys
here = pathlib.Path(__file__).parent


def change(path, *pairs):
    file = pathlib.Path(path)
    text = file.read_text()
    for old, new in pairs:
        if text.count(old) < 1: sys.exit(f"{path}: no {old!r}")
        text = text.replace(old, new)
    file.write_text(text)


packages = "ios/Packages/"
root = packages + "TollFeatures/Sources/TollFeatures/App/RootView.swift"
if sys.argv[1] == "earlier":
    pathlib.Path(packages + "TollFeatures/Sources/TollFeatures/App/Probe.swift").write_text((here / "Probe.swift").read_text())
    change(root,
           ("TimelineView(.everyMinute) { context in", "ProbeClock(Probe.outer, 0) { date in"),
           ("night(at: context.date)", "night(at: date)"),
           ("TimelineView(.everyMinute) { _ in", "ProbeClock(Probe.inner, 1) { _ in"),
           ("    TollChrome.apply()\n", "    TollChrome.apply()\n    Probe.start\n"))
else:
    pathlib.Path(packages + "Next/Sources/Next/Probe.swift").write_text((here / "Probe.swift").read_text())
    change(root,
           ("  public init(lock: AnyView) { self.lock = lock }", "  public init(lock: AnyView) {\n    self.lock = lock\n    Probe.start\n  }"),
           ("    if let render = NextRoot", '    if CommandLine.arguments.contains("-lockpage") {\n      lock\n    } else if let render = NextRoot'))
    change(packages + "Next/Sources/Next/NextRoot.swift",
           ("{ Date(timeIntervalSince1970: 1_798_068_000) }", "{ Date() }"),
           ("clock: now, runs: false", "clock: now, runs: true"))
    change(packages + "Next/Sources/Next/PagesDemo.swift", ("PageWindows(runs: false)", "PageWindows(runs: true)"))
    change(packages + "Next/Sources/Next/PageWindows.swift",
           ("window: window, now: time, span: backdrop.span,", "window: ProbeWindow.id ?? window, now: time, span: ProbeWindow.span ?? backdrop.span,"))
    with open(packages + "Next/Sources/Next/PageWindows.swift", "a") as file:
        file.write('''
enum ProbeWindow {
  static let id: WindowID? = Probe.value("-window").map { WindowID(rawValue: $0) }
  /// A lock time so many seconds from the launch.
  static let span: Span? = Probe.value("-lock").flatMap { Double($0) }.map { seconds -> Span in
    let lock = Date().addingTimeInterval(seconds)
    return Span(lock: lock, unlock: lock.addingTimeInterval(28_800))
  }
}
''')
