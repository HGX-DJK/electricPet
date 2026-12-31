"""Generate Android launcher icons, adaptive foreground, splash icons, and desktop icons
from a high-resolution full-bleed square master image.

Usage:
    python tool/generate_android_icons.py <path_to_master_image>
"""

from __future__ import annotations

import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance


def center_crop_zoom(img: Image.Image, zoom: float) -> Image.Image:
    """Crop symmetrically around the center so zoom=1.20 fills the icon nicely."""
    if zoom <= 1.0:
        return img
    w, h = img.size
    cw = int(round(w / zoom))
    ch = int(round(h / zoom))
    x0 = (w - cw) // 2
    y0 = (h - ch) // 2
    return img.crop((x0, y0, x0 + cw, y0 + ch))


def make_squircle_mask(size: int, radius_ratio: float = 0.225, supersample: int = 4) -> Image.Image:
    """Render an anti-aliased rounded-square (squircle-like) alpha mask."""
    big = size * supersample
    mask = Image.new("L", (big, big), 0)
    draw = ImageDraw.Draw(mask)
    r = int(round(big * radius_ratio))
    draw.rounded_rectangle([0, 0, big - 1, big - 1], radius=r, fill=255)
    return mask.resize((size, size), Image.Resampling.LANCZOS)


def make_circle_mask(size: int, supersample: int = 4) -> Image.Image:
    """Render an anti-aliased true circular alpha mask."""
    big = size * supersample
    mask = Image.new("L", (big, big), 0)
    draw = ImageDraw.Draw(mask)
    draw.ellipse([0, 0, big - 1, big - 1], fill=255)
    return mask.resize((size, size), Image.Resampling.LANCZOS)


def add_subtle_inner_rim(rgba: Image.Image, mask: Image.Image, shape: str) -> Image.Image:
    """Add a very delicate top-edge inner sheen so the icon feels polished on any wallpaper."""
    size = rgba.size[0]
    overlay = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    stroke = max(1, size // 64)
    inset = stroke // 2 + 1
    if shape == "circle":
        draw.ellipse(
            [inset, inset, size - 1 - inset, size - 1 - inset],
            outline=(255, 250, 240, 72),
            width=stroke,
        )
    else:
        r = int(round(size * 0.225)) - inset
        draw.rounded_rectangle(
            [inset, inset, size - 1 - inset, size - 1 - inset],
            radius=max(1, r),
            outline=(255, 250, 240, 72),
            width=stroke,
        )
    out = Image.alpha_composite(rgba, overlay)
    out.putalpha(mask)
    return out


def make_masked_icon(master: Image.Image, size: int, zoom: float, shape: str) -> Image.Image:
    cropped = center_crop_zoom(master, zoom).resize((size, size), Image.Resampling.LANCZOS).convert("RGBA")
    mask = make_circle_mask(size) if shape == "circle" else make_squircle_mask(size)
    cropped.putalpha(mask)
    if size >= 72:
        cropped = add_subtle_inner_rim(cropped, mask, shape)
    return cropped


def make_launch_icon(master: Image.Image, size: int, zoom: float = 1.24) -> Image.Image:
    """Create a splash icon with a soft warm shadow around a crisp squircle badge."""
    pad = max(10, int(round(size * 0.08)))
    badge_size = size - pad * 2
    badge = make_masked_icon(master, badge_size, zoom=zoom, shape="squircle")

    shadow_alpha = badge.getchannel("A").point(lambda a: int(a * 0.22))
    shadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    shadow_layer = Image.new("RGBA", (badge_size, badge_size), (76, 29, 149, 255))
    shadow_layer.putalpha(shadow_alpha)
    shadow.paste(shadow_layer, (pad, pad + max(3, size // 48)), shadow_layer)
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=max(4, size // 28)))

    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas = Image.alpha_composite(canvas, shadow)
    canvas.paste(badge, (pad, pad), badge)
    return canvas


def main() -> None:
    if len(sys.argv) < 2:
        print("Usage: python tool/generate_android_icons.py <master_image_path>")
        sys.exit(1)

    master_path = Path(sys.argv[1])
    if not master_path.is_file():
        raise FileNotFoundError(f"Master image not found: {master_path}")

    repo_root = Path(__file__).resolve().parent.parent
    res_dir = repo_root / "flutter_pet" / "android" / "app" / "src" / "main" / "res"

    master = Image.open(master_path).convert("RGBA")
    # Make sure master is square via center crop
    mw, mh = master.size
    side = min(mw, mh)
    master = master.crop(((mw - side) // 2, (mh - side) // 2, (mw + side) // 2, (mh + side) // 2))
    # Slight saturation & crispness lift so it pops cleanly at small launcher sizes
    master = ImageEnhance.Color(master).enhance(1.06)
    master = ImageEnhance.Contrast(master).enhance(1.04)

    # 1. Legacy squircle & true circular launcher icons (slightly zoomed so Poko reads big & crisp)
    legacy_sizes = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, size in legacy_sizes.items():
        out_dir = res_dir / folder
        out_dir.mkdir(parents=True, exist_ok=True)
        make_masked_icon(master, size, zoom=1.28, shape="squircle").save(out_dir / "ic_launcher.png", "PNG", optimize=True)
        make_masked_icon(master, size, zoom=1.22, shape="circle").save(out_dir / "ic_launcher_round.png", "PNG", optimize=True)

    # 2. Android 8+ adaptive foreground (108dp canvas, keep Poko cleanly inside the 72dp safe zone)
    # The master already has generous margin (~25%+ on all sides), so zoom=1.08 keeps every mask safe.
    fg_sizes = {
        "mipmap-mdpi": 108,
        "mipmap-hdpi": 162,
        "mipmap-xhdpi": 216,
        "mipmap-xxhdpi": 324,
        "mipmap-xxxhdpi": 432,
    }
    for folder, size in fg_sizes.items():
        out_dir = res_dir / folder
        out_dir.mkdir(parents=True, exist_ok=True)
        fg = center_crop_zoom(master, 1.06).resize((size, size), Image.Resampling.LANCZOS)
        fg.save(out_dir / "ic_launcher_foreground.png", "PNG", optimize=True)

    # 3. Splash screen standalone icons (prevents <bitmap> crashing on adaptive icon XMLs)
    splash_sizes = {
        "drawable-xxhdpi": 192,
        "drawable-xxxhdpi": 256,
    }
    for folder, size in splash_sizes.items():
        out_dir = res_dir / folder
        out_dir.mkdir(parents=True, exist_ok=True)
        make_launch_icon(master, size, zoom=1.26).save(out_dir / "launch_icon.png", "PNG", optimize=True)

    # 4. Also keep desktop app.png / app.ico visually unified with Android
    assets_dir = repo_root / "assets"
    assets_dir.mkdir(parents=True, exist_ok=True)
    desktop_icon = make_masked_icon(master, 256, zoom=1.26, shape="squircle")
    desktop_icon.save(assets_dir / "app.png", "PNG", optimize=True)
    desktop_icon.save(
        assets_dir / "app.ico",
        format="ICO",
        sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)],
    )

    print("Generated Android mipmap icons, adaptive foregrounds, splash icons, and desktop assets.")


if __name__ == "__main__":
    main()
