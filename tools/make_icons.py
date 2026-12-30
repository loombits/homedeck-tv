"""Renders HomeDeck's Android launcher icons and TV banner from the SVGs in resources/icon.

Run from anywhere:  python tools/make_icons.py
Needs: resvg_py, Pillow.

Writes into app/android/app/src/main/res:
- mipmap-*/ic_launcher.png             legacy icon (the full rounded-square design)
- mipmap-*/ic_launcher_foreground.png  adaptive foreground: white house + blue windows on transparent,
                                       kept inside the 66 dp safe zone of the 108 dp canvas
- mipmap-anydpi-v26/ic_launcher.xml    adaptive icon (background colour #4C8DFF)
- values/ic_launcher_background.xml    that colour
- drawable-xhdpi/banner.png            320x180 TV banner, rendered at 2x and downscaled for smoother text
"""

import io
import re
from pathlib import Path

import resvg_py
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ICON_SVG = ROOT / "resources" / "icon" / "homedeck-icon.svg"
BANNER_SVG = ROOT / "resources" / "icon" / "homedeck-banner.svg"
RES = ROOT / "app" / "android" / "app" / "src" / "main" / "res"

BACKGROUND_COLOUR = "#4C8DFF"

# Launcher icon size (dp 48) and adaptive canvas size (dp 108) in pixels per density.
DENSITIES = {"mdpi": 1.0, "hdpi": 1.5, "xhdpi": 2.0, "xxhdpi": 3.0, "xxxhdpi": 4.0}

# The house in homedeck-icon.svg spans about x 33-223, y 33-221 (path plus its 10 px stroke).
HOUSE_CENTRE = (128, 127)
HOUSE_SIZE = 190
SAFE_ZONE_DP = 62  # a little inside the 66 dp circle every launcher mask keeps visible


def render(svg: str | None = None, path: Path | None = None, width: int = 0, height: int = 0) -> Image.Image:
    data = resvg_py.svg_to_bytes(
        svg_string=svg, svg_path=str(path) if path else None, width=width, height=height
    )
    return Image.open(io.BytesIO(bytes(data))).convert("RGBA")


def foreground_svg() -> str:
    """The house and windows from the main icon, centred on a transparent 108x108 canvas."""
    source = ICON_SVG.read_text(encoding="utf-8")
    house = re.search(r"<path .*?/>", source, re.S).group(0)
    windows = re.search(r'<g fill="#3A78E8">.*?</g>', source, re.S).group(0)
    scale = SAFE_ZONE_DP / HOUSE_SIZE
    cx, cy = HOUSE_CENTRE
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="108" height="108" viewBox="0 0 108 108">'
        f'<g transform="translate(54 54) scale({scale:.5f}) translate({-cx} {-cy})">{house}{windows}</g></svg>'
    )


def write_png(image: Image.Image, target: Path) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    image.save(target, optimize=True)
    print(f"  {target.relative_to(ROOT)}  {image.width}x{image.height}")


def main() -> None:
    fg = foreground_svg()
    for name, factor in DENSITIES.items():
        folder = RES / f"mipmap-{name}"
        icon = round(48 * factor)
        canvas = round(108 * factor)
        write_png(render(path=ICON_SVG, width=icon, height=icon), folder / "ic_launcher.png")
        write_png(render(svg=fg, width=canvas, height=canvas), folder / "ic_launcher_foreground.png")

    adaptive = RES / "mipmap-anydpi-v26" / "ic_launcher.xml"
    adaptive.parent.mkdir(parents=True, exist_ok=True)
    adaptive.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background" />\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
        "</adaptive-icon>\n",
        encoding="utf-8",
    )
    colour = RES / "values" / "ic_launcher_background.xml"
    colour.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<resources>\n"
        f'    <color name="ic_launcher_background">{BACKGROUND_COLOUR}</color>\n'
        "</resources>\n",
        encoding="utf-8",
    )
    print(f"  {adaptive.relative_to(ROOT)}\n  {colour.relative_to(ROOT)}")

    banner = render(path=BANNER_SVG, width=640, height=360).resize((320, 180), Image.LANCZOS)
    write_png(banner, RES / "drawable-xhdpi" / "banner.png")


if __name__ == "__main__":
    main()
