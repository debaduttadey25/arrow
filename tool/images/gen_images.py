"""Generates Arrow Escape brand artwork (icons, adaptive icon layers, splash logo,
Play Store feature graphic and store icon) with Pillow.

Run from the project root:

    python tool/images/gen_images.py
"""

from __future__ import annotations

import math
import os

from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join("assets", "branding")
STORE = "store"
os.makedirs(OUT, exist_ok=True)
os.makedirs(STORE, exist_ok=True)

# Brand palette
INDIGO_DARK = (27, 20, 94)
INDIGO = (59, 46, 214)
VIOLET = (109, 40, 217)
CORAL = (255, 107, 87)
AMBER = (255, 178, 63)
MINT = (46, 230, 168)
SKY = (56, 189, 248)
PINK = (255, 93, 143)
YELLOW = (255, 209, 102)
WHITE = (255, 255, 255)


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(len(a)))


def linear_gradient(size, c0, c1, angle_deg=45.0):
    """Linear gradient image (RGBA) of given size."""
    w, h = size
    # Build small gradient then resize for speed
    small = 256
    g = Image.new("RGB", (small, small))
    px = g.load()
    rad = math.radians(angle_deg)
    dx, dy = math.cos(rad), math.sin(rad)
    for y in range(small):
        for x in range(small):
            u = (x / (small - 1) - 0.5) * dx + (y / (small - 1) - 0.5) * dy
            t = min(1.0, max(0.0, u + 0.5))
            px[x, y] = lerp(c0, c1, t)
    return g.resize((w, h), Image.BICUBIC).convert("RGBA")


def rounded_mask(size, box, radius):
    mask = Image.new("L", size, 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle(box, radius=radius, fill=255)
    return mask


def arrow_polygon(cx, cy, length, angle_deg, shaft_ratio=0.2, head_ratio=0.42, head_len=0.46):
    """Chunky arrow polygon pointing right at angle 0 (clockwise degrees, -45 = up-right)."""
    half_shaft = shaft_ratio * length / 2
    half_head = head_ratio * length
    body_end = length / 2 - length * head_len
    pts = [
        (-length / 2, -half_shaft),
        (body_end, -half_shaft),
        (body_end, -half_head),
        (length / 2, 0),
        (body_end, half_head),
        (body_end, half_shaft),
        (-length / 2, half_shaft),
    ]
    rad = math.radians(angle_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    return [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts]


def draw_arrow_layer(size, cx, cy, length, angle, color_a, color_b, ss=2, shadow=True,
                     round_join=True, outline=None):
    """Returns an RGBA layer with a gradient-filled chunky arrow (optionally shadowed)."""
    W, H = size[0] * ss, size[1] * ss
    poly = arrow_polygon(cx * ss, cy * ss, length * ss, angle)
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon(poly, fill=255)
    if round_join:
        # round the corners slightly by blurring + thresholding
        mask = mask.filter(ImageFilter.GaussianBlur(radius=length * ss * 0.022))
        mask = mask.point(lambda v: 255 if v > 110 else 0)
    # gradient across the arrow's bounding box
    xs = [p[0] for p in poly]
    ys = [p[1] for p in poly]
    box = (int(min(xs)), int(min(ys)), int(max(xs)) + 1, int(max(ys)) + 1)
    grad = linear_gradient((W, H), color_a, color_b, angle_deg=angle + 60)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    layer.paste(grad, (0, 0), mask)
    if outline:
        edge = Image.new("RGBA", (W, H), outline)
        edge.putalpha(mask)
        layer = Image.alpha_composite(edge, layer)
    out = layer
    if shadow:
        sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        sh.paste((10, 6, 50, 110), (0, 0), mask)
        sh = sh.filter(ImageFilter.GaussianBlur(radius=length * ss * 0.035))
        out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        out.alpha_composite(sh, (int(length * ss * 0.02), int(length * ss * 0.055)))
        out.alpha_composite(layer)
    return out


def draw_mark(size, ss=2, foreground_only=False, monochrome=False):
    """Draws the Arrow Escape logo mark (a board tile with arrows, one escaping up-right)."""
    S = size * ss
    canvas = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    def P(v):
        return int(round(v * S / 1024))

    if not foreground_only:
        bg = linear_gradient((S, S), (46, 30, 168), (108, 44, 224), angle_deg=55)
        # soft warm glow in top-right corner
        glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow)
        gd.ellipse((P(560), P(-220), P(1300), P(520)), fill=(255, 138, 76, 90))
        glow = glow.filter(ImageFilter.GaussianBlur(radius=P(170)))
        bg.alpha_composite(glow)
        # subtle inner vignette at the bottom
        vig = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        ImageDraw.Draw(vig).ellipse((P(-300), P(560), P(1324), P(1500)), fill=(12, 8, 60, 150))
        vig = vig.filter(ImageFilter.GaussianBlur(radius=P(140)))
        bg.alpha_composite(vig)
        canvas.alpha_composite(bg)

    # Board panel
    panel = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    pd = ImageDraw.Draw(panel)
    panel_box = (P(160), P(196), P(864), P(900))
    pd.rounded_rectangle(panel_box, radius=P(150), fill=(255, 255, 255, 30))
    pd.rounded_rectangle(panel_box, radius=P(150), outline=(255, 255, 255, 70), width=P(10))
    # inner grid dots (subtle)
    for gy in range(4):
        for gx in range(4):
            cx = P(280 + gx * 155)
            cy = P(320 + gy * 155)
            pd.ellipse((cx - P(9), cy - P(9), cx + P(9), cy + P(9)), fill=(255, 255, 255, 26))
    canvas.alpha_composite(panel)

    if monochrome:
        col = (255, 255, 255, 255)
        # Small arrows as silhouettes
        for (cx, cy, ln, ang) in [(320, 730, 250, -90), (560, 760, 250, 180)]:
            poly = arrow_polygon(P(cx), P(cy), P(ln), ang)
            ImageDraw.Draw(canvas).polygon(poly, fill=col)
        big = arrow_polygon(P(560), P(470), P(600), -45)
        ImageDraw.Draw(canvas).polygon(big, fill=col)
    else:
        # small arrows inside the board
        for (cx, cy, ln, ang, ca, cb) in [
            (332, 742, 250, -90, MINT, (24, 190, 170)),
            (568, 764, 250, 180, YELLOW, (255, 150, 70)),
            (770, 742, 210, -140, SKY, (70, 130, 255)),
        ]:
            layer = draw_arrow_layer((S, S), P(cx), P(cy), P(ln), ang, ca, cb, ss=1, shadow=True)
            canvas.alpha_composite(layer)

        # speed lines for the escaping arrow
        lines = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        ld = ImageDraw.Draw(lines)
        for (x0, y0, x1, y1, wdt, alpha) in [
            (250, 520, 330, 440, 22, 70),
            (190, 410, 236, 364, 18, 55),
            (330, 610, 372, 568, 16, 50),
        ]:
            ld.line((P(x0), P(y0), P(x1), P(y1)), fill=(255, 255, 255, alpha), width=P(wdt))
            r = P(wdt) // 2
            for (ex, ey) in [(P(x0), P(y0)), (P(x1), P(y1))]:
                ld.ellipse((ex - r, ey - r, ex + r, ey + r), fill=(255, 255, 255, alpha))
        canvas.alpha_composite(lines)

        # big escaping arrow
        big = draw_arrow_layer((S, S), P(566), P(470), P(610), -45, (255, 224, 120), (255, 96, 88), ss=1, shadow=True)
        canvas.alpha_composite(big)
        # highlight stripe along the big arrow
        hl = draw_arrow_layer((S, S), P(558), P(462), P(540), -45, (255, 255, 255), (255, 255, 255), ss=1, shadow=False)
        hl.putalpha(hl.split()[3].point(lambda v: int(v * 0.28)))
        canvas.alpha_composite(hl)

        # confetti dots
        conf = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        cd = ImageDraw.Draw(conf)
        for (cx, cy, r, col) in [
            (868, 250, 26, SKY + (255,)),
            (930, 390, 18, YELLOW + (255,)),
            (920, 120, 14, MINT + (255,)),
            (760, 140, 12, PINK + (255,)),
            (120, 760, 20, PINK + (225,)),
        ]:
            cd.ellipse((P(cx - r), P(cy - r), P(cx + r), P(cy + r)), fill=col)
        canvas.alpha_composite(conf)

    return canvas.resize((size, size), Image.LANCZOS)


def rounded_app_icon(mark, size=1024, radius_ratio=0.225):
    # The mark is full-bleed; round the corners for legacy launchers / store use.
    mask = rounded_mask((size, size), (0, 0, size - 1, size - 1), int(size * radius_ratio))
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(mark, (0, 0), mask)
    return out


def foreground_layer(size=1024):
    """Adaptive icon foreground: the arrows + panel scaled into the 66% safe zone."""
    inner = draw_mark(1024, ss=2, foreground_only=True)
    # scale inner content to ~66% around the centre
    content = inner.crop((120, 120, 904, 904))  # trim transparent margins
    target = int(size * 0.66)
    content = content.resize((target, target), Image.LANCZOS)
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    layer.alpha_composite(content, ((size - target) // 2, (size - target) // 2 + int(size * 0.012)))
    return layer


def adaptive_background(size=1024):
    bg = linear_gradient((size, size), (46, 30, 168), (108, 44, 224), angle_deg=55)
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((size * 0.55, -size * 0.2, size * 1.3, size * 0.5), fill=(255, 138, 76, 90))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=size * 0.17))
    bg.alpha_composite(glow)
    return bg


def feature_graphic(w=1024, h=500):
    ss = 2
    W, H = w * ss, h * ss
    bg = linear_gradient((W, H), (34, 22, 128), (99, 44, 218), angle_deg=25)
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((W * 0.55, -H * 0.7, W * 1.25, H * 0.95), fill=(255, 138, 76, 95))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=H * 0.22))
    bg.alpha_composite(glow)

    # decorative panel on the right side (drawn on an overlay so alpha blends correctly)
    panel = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(panel)
    box = (int(W * 0.66), int(H * 0.12), int(W * 0.95), int(H * 0.9))
    d.rounded_rectangle(box, radius=int(H * 0.12), fill=(255, 255, 255, 38), outline=(255, 255, 255, 95), width=6 * ss)
    bg.alpha_composite(panel)
    for (cx, cy, ln, ang, ca, cb) in [
        (0.705, 0.70, 0.115, -90, MINT, (24, 190, 170)),
        (0.775, 0.72, 0.115, 180, YELLOW, (255, 150, 70)),
        (0.845, 0.70, 0.10, -140, SKY, (70, 130, 255)),
    ]:
        bg.alpha_composite(draw_arrow_layer((W, H), int(W * cx), int(H * cy), int(H * ln), ang, ca, cb, ss=1))
    bg.alpha_composite(draw_arrow_layer((W, H), int(W * 0.80), int(H * 0.43), int(H * 0.33), -45,
                                        (255, 224, 120), (255, 96, 88), ss=1))
    for (cx, cy, r, col) in [(0.645, 0.2, 14, SKY), (0.655, 0.82, 10, YELLOW), (0.94, 0.2, 11, MINT),
                             (0.61, 0.62, 8, PINK), (0.975, 0.36, 8, PINK)]:
        rr = int(r * ss * 1.4)
        xx, yy = int(W * cx), int(H * cy)
        ImageDraw.Draw(bg).ellipse((xx - rr, yy - rr, xx + rr, yy + rr), fill=col + (255,))

    # Logo text (overlay layer for clean alpha blending)
    font = load_font(int(H * 0.21))
    small = load_font(int(H * 0.07), bold=False)
    text_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    td = ImageDraw.Draw(text_layer)
    x0 = int(W * 0.07)
    draw_text_with_spacing(td, (x0, int(H * 0.18)), "ARROW", font, (255, 255, 255, 255), ss)
    draw_text_with_spacing(td, (x0, int(H * 0.4)), "ESCAPE", font, (255, 200, 87, 255), ss)
    td.rounded_rectangle((x0, int(H * 0.655), x0 + int(W * 0.42), int(H * 0.655) + 6 * ss), radius=3 * ss,
                         fill=(255, 200, 87, 230))
    draw_text_with_spacing(td, (x0, int(H * 0.71)), "TAP. CLEAR. ESCAPE.", small, (225, 222, 255, 235), ss, spacing=0.02)
    bg.alpha_composite(text_layer)
    return bg.convert("RGB").resize((w, h), Image.LANCZOS)


def load_font(px, bold=True):
    from PIL import ImageFont
    candidates = [
        os.path.join("assets", "fonts", "Fredoka.ttf"),
        r"C:\Windows\Fonts\segoeuib.ttf",
        r"C:\Windows\Fonts\arialbd.ttf",
    ]
    for c in candidates:
        if os.path.exists(c):
            try:
                f = ImageFont.truetype(c, px)
                if bold and c.endswith("Fredoka.ttf"):
                    try:
                        f.set_variation_by_axes([600, 700])  # wdth, wght for Fredoka
                    except Exception:
                        try:
                            f.set_variation_by_axes([700])
                        except Exception:
                            pass
                return f
            except Exception:
                continue
    return ImageFont.load_default()


def draw_text_with_spacing(draw, xy, text, font, fill, ss, spacing=0.0):
    x, y = xy
    for ch in text:
        draw.text((x, y), ch, font=font, fill=fill)
        w = draw.textlength(ch, font=font)
        x += w + spacing * font.size


def main():
    mark = draw_mark(1024, ss=2)
    icon = rounded_app_icon(mark, 1024)
    icon.save(os.path.join(OUT, "app_icon.png"))
    icon.resize((512, 512), Image.LANCZOS).save(os.path.join(STORE, "icon_512.png"))
    mark.save(os.path.join(OUT, "app_icon_full.png"))

    adaptive_background(1024).save(os.path.join(OUT, "app_icon_background.png"))
    foreground_layer(1024).save(os.path.join(OUT, "app_icon_foreground.png"))
    mono = draw_mark(1024, ss=2, foreground_only=True, monochrome=True)
    content = mono.crop(mono.getbbox())
    target = int(1024 * 0.60)
    content = content.resize((target, int(target * content.height / content.width)), Image.LANCZOS)
    layer = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    layer.alpha_composite(content, ((1024 - content.width) // 2, (1024 - content.height) // 2))
    layer.save(os.path.join(OUT, "app_icon_monochrome.png"))

    # Splash logo: mark without the rounded-square background, used on dark splash bg
    splash = draw_mark(1024, ss=2)
    splash.save(os.path.join(OUT, "splash_logo.png"))

    # Small in-app raster logo (for places that want an image rather than a CustomPainter)
    draw_mark(512, ss=2).save(os.path.join(OUT, "logo_mark.png"))

    feature_graphic().save(os.path.join(STORE, "feature_graphic_1024x500.png"))
    print("Brand artwork written to", OUT, "and", STORE)


if __name__ == "__main__":
    main()
