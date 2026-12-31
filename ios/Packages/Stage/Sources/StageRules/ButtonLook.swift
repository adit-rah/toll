import Pages
import Promises

/// How a button is drawn. One that can't be tapped yet is never a faded slab: it's a quiet
/// block whose words can still be read.
public struct ButtonLook: Equatable, Sendable {
  public enum Shape: Equatable, Sendable { case filled, quiet, delete, bare }
  public enum Ink: Equatable, Sendable { case words, onFill, second, delete }

  public let shape: Shape
  public let ink: Ink

  public init(_ shape: Shape, _ ink: Ink) {
    (self.shape, self.ink) = (shape, ink)
  }

  public init(_ kind: PageButton.Kind, enabled: Bool) {
    let shape: Shape =
      switch kind {
      case .main: enabled ? .filled : .quiet
      case .quiet: .quiet
      case .delete: enabled ? .delete : .quiet
      case .words: .bare
      }
    let ink: Ink =
      !enabled ? .second : shape == .filled ? .onFill : kind == .delete ? .delete : .words
    self.init(shape, ink)
  }
}
