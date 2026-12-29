#if os(iOS)
  import Promises
  import SwiftUI
  import UIKit

  /// What's on the screen while a picture or film is made: iPhone's own spinner, and its own button
  /// to stop. It answers once, with how it ended.
  public final class MakingSheet: UIViewController {
    private let make: @MainActor () async -> ShareMade
    private let answer: @MainActor (ShareMade) -> Void
    private var making: Task<Void, Never>?

    public init(
      _ window: WindowID, film: Bool, mark: some View,
      answer: @escaping @MainActor (ShareMade) -> Void
    ) {
      make = { await ShareMaking.make(window, film: film, mark: mark) }
      self.answer = answer
      super.init(nibName: nil, bundle: nil)
      isModalInPresentation = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    public override func viewDidLoad() {
      super.viewDidLoad()
      view.backgroundColor = .systemBackground
      let spinner = UIActivityIndicatorView(style: .large)
      spinner.startAnimating()
      let close = UIButton(type: .close, primaryAction: UIAction { [weak self] _ in self?.stop() })
      for part in [spinner, close] {
        part.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(part)
      }
      let safe = view.safeAreaLayoutGuide
      NSLayoutConstraint.activate([
        spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
        spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        close.topAnchor.constraint(equalTo: safe.topAnchor, constant: 16),
        close.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
        close.widthAnchor.constraint(greaterThanOrEqualToConstant: 44),
        close.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
      ])
      NotificationCenter.default.addObserver(
        self, selector: #selector(stop), name: UIApplication.didEnterBackgroundNotification,
        object: nil)
    }

    public override func viewDidAppear(_ animated: Bool) {
      super.viewDidAppear(animated)
      guard making == nil else { return }
      making = Task {
        let made = await make()
        dismiss(animated: true) { [answer] in answer(made) }
      }
    }

    public override func accessibilityPerformEscape() -> Bool {
      stop()
      return true
    }

    @objc private func stop() { making?.cancel() }
  }
#endif
