import Pages
import Promises

/// How a button is drawn. One that can't be tapped yet is never a faded slab: it's an outline whose
/// words can still be read.
public struct ButtonLook: Equatable, Sendable {
  public enum Shape: Equatable, Sendable { case filled, outline, delete, bare }
  public enum Ink: Equatable, Sendable { case words, onFill, second, delete }

  public let shape: Shape
  public let ink: Ink

  public init(_ shape: Shape, _ ink: Ink) {
    (self.shape, self.ink) = (shape, ink)
  }

  /// `fills` is whether this light fills a main button at all.
  public init(_ kind: PageButton.Kind, enabled: Bool, fills: Bool) {
    let shape: Shape =
      switch kind {
      case .main: fills && enabled ? .filled : .outline
      case .outline: .outline
      case .delete: enabled ? .delete : .outline
      case .words, .link: .bare
      }
    let ink: Ink =
      !enabled ? .second : shape == .filled ? .onFill : kind == .delete ? .delete : .words
    self.init(shape, ink)
  }
}
