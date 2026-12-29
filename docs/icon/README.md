# The app icon

**History.** The app now wears one lit window in a dark roof, made by `ios/scripts/make-icon.py`. What follows is about the icon before it.

Horizon: the last light over the land, under the evening sky, with one star (D125). These SVGs are the sources of the three 1024 × 1024 PNGs in `ios/App/Assets.xcassets/AppIcon.appiconset`, drawn from design §2.3's sky palette.

- `default.svg`: the icon, full-bleed and opaque; iOS masks the shape.
- `dark.svg`: the dark appearance, with a transparent background so the system's dark backdrop shows through.
- `tinted.svg`: the tinted appearance, in grayscale; iOS applies the tint by brightness.
- `background.svg` and `foreground.svg`: the same art split in two layers, for a layered Icon Composer `.icon` made later on a Mac.

To change the icon, edit the SVGs, render each at 1024 × 1024 (the default and tinted ones with no alpha channel), and replace the PNGs.
