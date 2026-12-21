"""Build full-bleed Android launcher icons from assets/icon.png."""

from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "assets" / "icon.png"
RES = ROOT / "android" / "app" / "src" / "main" / "res"

MIPMAP = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}
ADAPTIVE = {
    "drawable-mdpi": 108,
    "drawable-hdpi": 162,
    "drawable-xhdpi": 216,
    "drawable-xxhdpi": 324,
    "drawable-xxxhdpi": 432,
}


def near_white(rgb: np.ndarray) -> np.ndarray:
    return (rgb[:, :, 0] > 235) & (rgb[:, :, 1] > 235) & (rgb[:, :, 2] > 235)


def flood_from_border(mask: np.ndarray) -> np.ndarray:
    h, w = mask.shape
    seen = np.zeros((h, w), dtype=bool)
    queue = deque()
    for x in range(w):
        queue.append((0, x))
        queue.append((h - 1, x))
    for y in range(h):
        queue.append((y, 0))
        queue.append((y, w - 1))
    while queue:
        y, x = queue.popleft()
        if y < 0 or y >= h or x < 0 or x >= w or seen[y, x] or not mask[y, x]:
            continue
        seen[y, x] = True
        queue.append((y - 1, x))
        queue.append((y + 1, x))
        queue.append((y, x - 1))
        queue.append((y, x + 1))
    return seen


def dilate(mask: np.ndarray, radius: int) -> np.ndarray:
    h, w = mask.shape
    out = np.zeros_like(mask)
    ys, xs = np.where(mask)
    for y, x in zip(ys.tolist(), xs.tolist()):
        y0, y1 = max(0, y - radius), min(h, y + radius + 1)
        x0, x1 = max(0, x - radius), min(w, x + radius + 1)
        out[y0:y1, x0:x1] = True
    return out


def gradient(rgb: np.ndarray) -> np.ndarray:
    h, w = rgb.shape[:2]
    inset = 90
    tl = rgb[inset, inset].astype(np.float32)
    tr = rgb[inset, w - 1 - inset].astype(np.float32)
    bl = rgb[h - 1 - inset, inset].astype(np.float32)
    br = rgb[h - 1 - inset, w - 1 - inset].astype(np.float32)
    yy, xx = np.mgrid[0:h, 0:w]
    tx = (xx / (w - 1))[..., None]
    ty = (yy / (h - 1))[..., None]
    top = (1 - tx) * tl + tx * tr
    bot = (1 - tx) * bl + tx * br
    return ((1 - ty) * top + ty * bot).astype(np.uint8)


def save_resized(image: Image.Image, folder: str, name: str, size: int) -> None:
    path = RES / folder
    path.mkdir(parents=True, exist_ok=True)
    image.resize((size, size), Image.Resampling.LANCZOS).save(path / name, "PNG")


def main() -> None:
    src = Image.open(SRC).convert("RGBA")
    rgb = np.array(src)[:, :, :3].astype(np.uint8)
    white = near_white(rgb)
    exterior = flood_from_border(white)
    interior_white = white & ~exterior
    shield = dilate(interior_white, 14)

    background = gradient(rgb)
    full = background.copy()
    full[shield] = rgb[shield]

    foreground = np.zeros((rgb.shape[0], rgb.shape[1], 4), dtype=np.uint8)
    foreground[shield, :3] = rgb[shield]
    foreground[shield, 3] = 255

    full_img = Image.fromarray(full, "RGB")
    bg_img = Image.fromarray(background, "RGB")
    fg_img = Image.fromarray(foreground, "RGBA")

    for folder, size in MIPMAP.items():
        save_resized(full_img, folder, "ic_launcher.png", size)
        save_resized(full_img, folder, "ic_launcher_round.png", size)
    for folder, size in ADAPTIVE.items():
        save_resized(bg_img, folder, "ic_launcher_background.png", size)
        save_resized(fg_img, folder, "ic_launcher_foreground.png", size)

    anydpi = RES / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    xml = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
</adaptive-icon>
"""
    (anydpi / "ic_launcher.xml").write_text(xml, encoding="utf-8")
    (anydpi / "ic_launcher_round.xml").write_text(xml, encoding="utf-8")

    preview = ROOT / "tool" / "icon_preview"
    preview.mkdir(parents=True, exist_ok=True)
    full_img.save(preview / "fullbleed.png")
    bg_img.save(preview / "background.png")
    fg_img.save(preview / "foreground.png")
    print("launcher icons written")


if __name__ == "__main__":
    main()
