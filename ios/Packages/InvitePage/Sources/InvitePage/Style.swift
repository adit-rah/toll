import Foundation
import Look

enum Style {
  static var sheet: String {
    let page = Colors.listPage
    return """
      @font-face { font-family: Figtree; src: url(/Figtree.ttf); font-weight: 300 900; }
      html { background: \(hex(page)); }
      body { margin: 0; color: \(hex(Colors.text)); font: 100%/1.4 Figtree, -apple-system, sans-serif; }
      .view { position: fixed; inset: 0; z-index: -1; }
      .view svg { width: 100%; height: 100%; display: block; }
      main { box-sizing: border-box; min-height: 100vh; min-height: 100svh; max-width: 30rem;
        margin: 0 auto; display: flex; flex-direction: column;
        padding: calc(env(safe-area-inset-top) + 3rem) 1.5rem calc(env(safe-area-inset-bottom) + 1.5rem); }
      .name { margin: 0 0 1.5rem; font-weight: 600; font-size: 1.06rem; }
      h1 { margin: 0 0 1rem; font-weight: 500; font-size: 2.125rem; line-height: 1.15; }
      main > p { margin: 0; font-size: 1.19rem; }
      .room { flex: 1; min-height: 12rem; }
      .foot { margin: 0 -1.5rem -1.5rem; padding: 1.5rem;
        background: linear-gradient(\(hex(page))00, \(hex(page)) 1.5rem); }
      .about { font-size: 1.06rem; margin: 0 0 1rem; }
      .get, summary { display: flex; box-sizing: border-box; min-height: 3.5rem; padding: .75rem 1rem;
        align-items: center; justify-content: center; text-align: center; border-radius: 1rem;
        font-weight: 600; font-size: 1.06rem; }
      .get { background: \(hex(Colors.mainButton)); color: \(hex(Colors.onMainButton));
        text-decoration: none; }
      summary { margin-top: .75rem; cursor: pointer; list-style: none;
        border: 1px solid \(hex(Colors.text))\(byte(Colors.secondButtonLineAlpha)); }
      summary::-webkit-details-marker { display: none; }
      details p { text-align: center; margin: .75rem 0 0; }

      """
  }

  private static func hex(_ color: RGB) -> String {
    "#" + byte(color.red) + byte(color.green) + byte(color.blue)
  }
  private static func byte(_ share: Double) -> String {
    String(format: "%02x", Int((share * 255).rounded()))
  }
}
