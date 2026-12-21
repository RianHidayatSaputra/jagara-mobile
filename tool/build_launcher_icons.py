"""Draw the JAGARA launcher mark and export platform icon sizes."""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "android" / "app" / "src" / "main" / "res"
IOS = ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
WEB = ROOT / "web" / "icons"

FOREST = (7, 91, 70, 255)
FOREST_DEEP = (5, 74, 56, 255)
FOREST_LIT = (12, 112, 86, 255)
SHIELD = (247, 250, 248, 255)
PULSE = (7, 91, 70, 255)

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
SPLASH_LOGO = {
    "drawable-mdpi": 96,
    "drawable-hdpi": 144,
    "drawable-xhdpi": 192,
    "drawable-xxhdpi": 288,
    "drawable-xxxhdpi": 384,
}
SPLASH_ICON = {
    "drawable-mdpi": 240,
    "drawable-hdpi": 360,
    "drawable-xhdpi": 480,
    "drawable-xxhdpi": 720,
    "drawable-xxxhdpi": 960,
}
IOS_ICONS = {
    "Icon-App-20x20@1x.png": 20,
    "Icon-App-20x20@2x.png": 40,
    "Icon-App-20x20@3x.png": 60,
    "Icon-App-29x29@1x.png": 29,
    "Icon-App-29x29@2x.png": 58,
    "Icon-App-29x29@3x.png": 87,
    "Icon-App-40x40@1x.png": 40,
    "Icon-App-40x40@2x.png": 80,
    "Icon-App-40x40@3x.png": 120,
    "Icon-App-60x60@2x.png": 120,
    "Icon-App-60x60@3x.png": 180,
    "Icon-App-76x76@1x.png": 76,
    "Icon-App-76x76@2x.png": 152,
    "Icon-App-83.5x83.5@2x.png": 167,
    "Icon-App-1024x1024@1x.png": 1024,
}


def cubic(p0, p1, p2, p3, steps=28):
    points = []
    for i in range(steps + 1):
        t = i / steps
        u = 1 - t
        x = u**3 * p0[0] + 3 * u**2 * t * p1[0] + 3 * u * t**2 * p2[0] + t**3 * p3[0]
        y = u**3 * p0[1] + 3 * u**2 * t * p1[1] + 3 * u * t**2 * p2[1] + t**3 * p3[1]
        points.append((x, y))
    return points


def shield_polygon(cx, cy, width, height):
    left = cx - width / 2
    right = cx + width / 2
    top = cy - height / 2
    bottom = cy + height / 2
    peak = (cx, top)
    right_shoulder = (right, top + height * 0.27)
    right_waist = (right - width * 0.02, top + height * 0.50)
    tip = (cx, bottom)
    left_waist = (left + width * 0.02, top + height * 0.50)
    left_shoulder = (left, top + height * 0.27)

    path = []
    path += cubic(
        peak,
        (cx + width * 0.12, top + height * 0.01),
        (right - width * 0.16, top + height * 0.10),
        right_shoulder,
    )
    path += cubic(
        right_shoulder,
        (right + width * 0.012, top + height * 0.36),
        (right - width * 0.004, top + height * 0.43),
        right_waist,
    )[1:]
    path += cubic(
        right_waist,
        (right - width * 0.05, top + height * 0.74),
        (cx + width * 0.26, bottom - height * 0.08),
        tip,
    )[1:]
    path += cubic(
        tip,
        (cx - width * 0.26, bottom - height * 0.08),
        (left + width * 0.05, top + height * 0.74),
        left_waist,
    )[1:]
    path += cubic(
        left_waist,
        (left + width * 0.004, top + height * 0.43),
        (left - width * 0.012, top + height * 0.36),
        left_shoulder,
    )[1:]
    path += cubic(
        left_shoulder,
        (left + width * 0.16, top + height * 0.10),
        (cx - width * 0.12, top + height * 0.01),
        peak,
    )[1:]
    return path


def pulse_points(cx, cy, width):
    y = cy
    left = cx - width / 2
    span = width
    return [
        (left, y),
        (left + span * 0.16, y),
        (left + span * 0.26, y - span * 0.10),
        (left + span * 0.38, y + span * 0.16),
        (left + span * 0.50, y - span * 0.30),
        (left + span * 0.62, y + span * 0.16),
        (left + span * 0.74, y - span * 0.10),
        (left + span * 0.84, y),
        (left + span, y),
    ]


def draw_pulse(draw, points, color, stroke):
    draw.line(points, fill=color, width=stroke, joint="curve")
    radius = stroke / 2
    for x, y in (points[0], points[-1]):
        draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=color)


def background(size):
    image = Image.new("RGBA", (size, size), FOREST)
    pixels = image.load()
    for y in range(size):
        t = y / (size - 1)
        color = tuple(
            int(FOREST_LIT[i] * (1 - t) + FOREST_DEEP[i] * t) for i in range(3)
        ) + (255,)
        for x in range(size):
            pixels[x, y] = color
    return image


def draw_mark(image, shield_width, shield_height, center, pulse_width, stroke, shield_color, pulse_color):
    draw = ImageDraw.Draw(image)
    cx, cy = center
    draw.polygon(shield_polygon(cx, cy, shield_width, shield_height), fill=shield_color)
    draw_pulse(
        draw,
        pulse_points(cx, cy - shield_height * 0.02, pulse_width),
        pulse_color,
        stroke,
    )


def render_icon(size, shield_scale):
    scale = 4
    canvas = size * scale
    image = background(canvas)
    shield_w = canvas * shield_scale
    shield_h = shield_w * 1.18
    draw_mark(
        image,
        shield_w,
        shield_h,
        (canvas / 2, canvas * 0.50),
        shield_w * 0.62,
        max(8, int(canvas * 0.028)),
        SHIELD,
        PULSE,
    )
    return image.resize((size, size), Image.Resampling.LANCZOS)


def render_foreground(size, monochrome=False):
    scale = 4
    canvas = size * scale
    image = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    shield_w = canvas * 0.46
    shield_h = shield_w * 1.18
    shield_color = (255, 255, 255, 255) if monochrome else SHIELD
    pulse_color = (0, 0, 0, 0) if monochrome else PULSE
    draw = ImageDraw.Draw(image)
    cx, cy = canvas / 2, canvas * 0.50
    draw.polygon(shield_polygon(cx, cy, shield_w, shield_h), fill=shield_color)
    if monochrome:
        # Cut the pulse out of the shield so themed icons keep the mark.
        mask = Image.new("L", (canvas, canvas), 0)
        mask_draw = ImageDraw.Draw(mask)
        stroke = max(8, int(canvas * 0.026))
        points = pulse_points(cx, cy - shield_h * 0.02, shield_w * 0.62)
        mask_draw.line(points, fill=255, width=stroke, joint="curve")
        radius = stroke / 2
        for x, y in (points[0], points[-1]):
            mask_draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=255)
        pixels = image.load()
        cut = mask.load()
        for y in range(canvas):
            for x in range(canvas):
                amount = cut[x, y]
                if amount:
                    r, g, b, a = pixels[x, y]
                    pixels[x, y] = (r, g, b, int(a * (255 - amount) / 255))
    else:
        draw_pulse(
            draw,
            pulse_points(cx, cy - shield_h * 0.02, shield_w * 0.62),
            pulse_color,
            max(8, int(canvas * 0.026)),
        )
    return resize_rgba(image, size)


def rounded_badge(size, radius_ratio=0.22):
    icon = render_icon(size, 0.56).convert("RGBA")
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, size - 1, size - 1),
        radius=int(size * radius_ratio),
        fill=255,
    )
    badge = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    badge.paste(icon, (0, 0), mask)
    return badge


def resize_rgba(image, size):
    resized = image.convert("RGBa").resize((size, size), Image.Resampling.LANCZOS).convert("RGBA")
    pixels = resized.load()
    width, height = resized.size
    for y in range(height):
        for x in range(width):
            r, g, b, a = pixels[x, y]
            if a < 8:
                pixels[x, y] = (0, 0, 0, 0)
    return resized


def save(image, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, "PNG")


def main():
    master = render_icon(1024, 0.56)
    save(master.convert("RGB"), ROOT / "assets" / "icon.png")

    for folder, size in MIPMAP.items():
        icon = render_icon(size, 0.56).convert("RGB")
        save(icon, RES / folder / "ic_launcher.png")
        save(icon, RES / folder / "ic_launcher_round.png")

    for folder, size in ADAPTIVE.items():
        save(background(size).convert("RGB"), RES / folder / "ic_launcher_background.png")
        save(render_foreground(size), RES / folder / "ic_launcher_foreground.png")
        save(render_foreground(size, monochrome=True), RES / folder / "ic_launcher_monochrome.png")

    adaptive = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
    <monochrome android:drawable="@drawable/ic_launcher_monochrome"/>
</adaptive-icon>
"""
    anydpi = RES / "mipmap-anydpi-v26"
    (anydpi / "ic_launcher.xml").write_text(adaptive, encoding="utf-8")
    (anydpi / "ic_launcher_round.xml").write_text(adaptive, encoding="utf-8")

    for folder, size in SPLASH_LOGO.items():
        save(rounded_badge(size), RES / folder / "splash_logo.png")
    for folder, size in SPLASH_ICON.items():
        canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        badge = rounded_badge(int(size * 0.62))
        offset = (size - badge.size[0]) // 2
        canvas.paste(badge, (offset, offset), badge)
        save(canvas, RES / folder / "splash_icon.png")

    for name, size in IOS_ICONS.items():
        save(render_icon(size, 0.56).convert("RGB"), IOS / name)

    save(render_icon(192, 0.56).convert("RGB"), WEB / "Icon-192.png")
    save(render_icon(512, 0.56).convert("RGB"), WEB / "Icon-512.png")
    save(render_icon(192, 0.46).convert("RGB"), WEB / "Icon-maskable-192.png")
    save(render_icon(512, 0.46).convert("RGB"), WEB / "Icon-maskable-512.png")
    print("icons written")


if __name__ == "__main__":
    main()
