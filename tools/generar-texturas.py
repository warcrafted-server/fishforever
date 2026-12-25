"""Generate custom anti-aliased TGA UI textures for FishForever's three bobber styles.

All textures are rendered at 4x supersampling and downsampled with LANCZOS to
power-of-two RGBA uncompressed TGA files in Media/. Also outputs an optional
composite preview PNG when --preview <path> is passed.
"""

from __future__ import annotations

import argparse
import math
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
MEDIA_DIR = ROOT / "Media"

SS = 4  # 4x supersampling for crisp anti-aliasing


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * max(0.0, min(1.0, t))


def lerp_rgb(c1: tuple[int, int, int], c2: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(round(lerp(c1[0], c2[0], t))),
        int(round(lerp(c1[1], c2[1], t))),
        int(round(lerp(c1[2], c2[2], t))),
    )


def save_tga(img: Image.Image, name: str) -> Path:
    MEDIA_DIR.mkdir(parents=True, exist_ok=True)
    out = MEDIA_DIR / name
    img.convert("RGBA").save(out, format="TGA", compression=None)
    return out


def vertical_gradient_rgba(
    w: int,
    h: int,
    stops: list[tuple[float, tuple[int, int, int, int]]],
) -> Image.Image:
    """Create a vertical RGBA gradient from normalized stops [(y_frac, (r,g,b,a)), ...]."""
    img = Image.new("RGBA", (w, h))
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        c = stops[-1][1]
        for i in range(len(stops) - 1):
            t0, c0 = stops[i]
            t1, c1 = stops[i + 1]
            if t0 <= t <= t1:
                u = (t - t0) / max(1e-6, t1 - t0)
                c = (
                    int(round(lerp(c0[0], c1[0], u))),
                    int(round(lerp(c0[1], c1[1], u))),
                    int(round(lerp(c0[2], c1[2], u))),
                    int(round(lerp(c0[3], c1[3], u))),
                )
                break
        for x in range(w):
            px[x, y] = c
    return img


def apply_mask(img: Image.Image, mask: Image.Image) -> Image.Image:
    out = img.copy()
    a = out.getchannel("A")
    combined = ImageChops.multiply(a, mask)
    out.putalpha(combined)
    return out


def gen_glow_radial(size: int = 128) -> Image.Image:
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    px = img.load()
    cx = (size - 1) / 2.0
    cy = (size - 1) / 2.0
    max_r = size * 0.48
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - cx, y - cy) / max_r
            if d < 1.0:
                # Smooth cosine-bell falloff
                alpha = int(round(255 * ((1.0 - d * d) ** 2.2)))
                px[x, y] = (255, 255, 255, alpha)
    return img


def gen_glow_rect(size: int = 128) -> Image.Image:
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    draw = ImageDraw.Draw(img)
    pad = int(size * 0.16)
    draw.rounded_rectangle(
        [pad, pad, size - 1 - pad, size - 1 - pad],
        radius=int(size * 0.16),
        fill=(255, 255, 255, 255),
    )
    return img.filter(ImageFilter.GaussianBlur(radius=size * 0.085))


def gen_ring_mask(size: int = 128) -> Image.Image:
    hi = size * SS
    mask = Image.new("RGBA", (hi, hi), (255, 255, 255, 0))
    draw = ImageDraw.Draw(mask)
    pad = 2 * SS
    draw.ellipse([pad, pad, hi - 1 - pad, hi - 1 - pad], fill=(255, 255, 255, 255))
    return mask.resize((size, size), Image.Resampling.LANCZOS)


def gen_ring_track(size: int = 256) -> Image.Image:
    """Dark recessed circular channel with subtle compass ticks."""
    hi = size * SS
    cx = (hi - 1) / 2.0
    cy = (hi - 1) / 2.0
    r_outer = hi * 0.415
    r_inner = hi * 0.320

    base = Image.new("RGBA", (hi, hi), (0, 0, 0, 0))
    draw = ImageDraw.Draw(base)
    draw.ellipse(
        [cx - r_outer, cy - r_outer, cx + r_outer, cy + r_outer],
        fill=(10, 9, 8, 225),
    )
    # Subtle inner recessed highlight ring
    r_mid = (r_outer + r_inner) * 0.5
    draw.ellipse(
        [cx - r_mid, cy - r_mid, cx + r_mid, cy + r_mid],
        outline=(45, 38, 28, 85),
        width=int(hi * 0.014),
    )
    # Subtle compass tick marks every 30 degrees inside the track
    for deg in range(0, 360, 30):
        rad = math.radians(deg)
        is_cardinal = (deg % 90 == 0)
        t0 = r_inner + (r_outer - r_inner) * (0.12 if is_cardinal else 0.25)
        t1 = r_outer - (r_outer - r_inner) * (0.12 if is_cardinal else 0.25)
        x0, y0 = cx + math.cos(rad) * t0, cy + math.sin(rad) * t0
        x1, y1 = cx + math.cos(rad) * t1, cy + math.sin(rad) * t1
        draw.line(
            [(x0, y0), (x1, y1)],
            fill=(195, 168, 118, 95 if is_cardinal else 50),
            width=int(hi * (0.009 if is_cardinal else 0.005)),
        )

    # Punch out center hole cleanly
    hole = Image.new("L", (hi, hi), 255)
    hdraw = ImageDraw.Draw(hole)
    hdraw.ellipse([cx - r_inner, cy - r_inner, cx + r_inner, cy + r_inner], fill=0)
    base = apply_mask(base, hole)
    return base.resize((size, size), Image.Resampling.LANCZOS)


def gen_ring_swipe(size: int = 256) -> Image.Image:
    """White anti-aliased progress arc texture with subtle radial sheen for Cooldown:SetSwipeTexture."""
    hi = size * SS
    cx = (hi - 1) / 2.0
    cy = (hi - 1) / 2.0
    r_outer = hi * 0.408
    r_inner = hi * 0.328
    r_mid = (r_outer + r_inner) * 0.5
    half_w = (r_outer - r_inner) * 0.5

    # Draw at target resolution directly with analytical AA + radial sheen
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    c = (size - 1) / 2.0
    ro = r_outer / SS
    ri = r_inner / SS
    rm = r_mid / SS
    hw = half_w / SS
    aa = 1.25
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c)
            if ri - aa <= d <= ro + aa:
                a_out = max(0.0, min(1.0, (ro + aa - d) / (2 * aa)))
                a_in = max(0.0, min(1.0, (d - (ri - aa)) / (2 * aa)))
                alpha = a_out * a_in
                # Subtle brighter core in the middle of the ring band
                band_t = abs(d - rm) / max(1e-6, hw)
                lum = int(round(lerp(255, 215, band_t * band_t)))
                px[x, y] = (lum, lum, lum, int(round(255 * alpha)))
    return img


def gen_ring_frame(size: int = 256) -> Image.Image:
    """Beveled metallic compass/nautical medallion frame with 4 cardinal pips (VeinAndBloom caliber)."""
    hi = size * SS
    cx = (hi - 1) / 2.0
    cy = (hi - 1) / 2.0

    # Metallic champagne-gold gradient (light top -> rich warm bronze bottom)
    metal = vertical_gradient_rgba(
        hi,
        hi,
        [
            (0.00, (244, 224, 178, 255)),
            (0.30, (214, 186, 132, 255)),
            (0.65, (158, 128, 82, 255)),
            (1.00, (112, 86, 52, 255)),
        ],
    )
    metal_bright = vertical_gradient_rgba(
        hi,
        hi,
        [
            (0.00, (255, 245, 218, 255)),
            (0.45, (230, 206, 158, 255)),
            (1.00, (145, 118, 76, 255)),
        ],
    )

    out = Image.new("RGBA", (hi, hi), (0, 0, 0, 0))

    def draw_beveled_ring(r_out: float, r_in: float, dark_pad: float) -> None:
        nonlocal out
        # 1) Dark outer & inner outline for crisp contrast on any background
        dark_layer = Image.new("RGBA", (hi, hi), (0, 0, 0, 0))
        dd = ImageDraw.Draw(dark_layer)
        dd.ellipse(
            [cx - (r_out + dark_pad), cy - (r_out + dark_pad), cx + (r_out + dark_pad), cy + (r_out + dark_pad)],
            fill=(16, 12, 8, 235),
        )
        hole = Image.new("L", (hi, hi), 255)
        hd = ImageDraw.Draw(hole)
        hd.ellipse(
            [cx - (r_in - dark_pad), cy - (r_in - dark_pad), cx + (r_in - dark_pad), cy + (r_in - dark_pad)],
            fill=0,
        )
        dark_layer = apply_mask(dark_layer, hole)
        out = Image.alpha_composite(out, dark_layer)

        # 2) Metallic ring body
        ring_mask = Image.new("L", (hi, hi), 0)
        md = ImageDraw.Draw(ring_mask)
        md.ellipse([cx - r_out, cy - r_out, cx + r_out, cy + r_out], fill=255)
        md.ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=0)
        body = apply_mask(metal, ring_mask)
        out = Image.alpha_composite(out, body)

        # 3) Inner specular highlight ridge
        ridge_mask = Image.new("L", (hi, hi), 0)
        rd = ImageDraw.Draw(ridge_mask)
        r_mid = (r_out + r_in) * 0.5
        w_ridge = max(2, int((r_out - r_in) * 0.28))
        rd.ellipse(
            [cx - r_mid, cy - r_mid, cx + r_mid, cy + r_mid],
            outline=180,
            width=w_ridge,
        )
        ridge = apply_mask(metal_bright, ridge_mask)
        out = Image.alpha_composite(out, ridge)

    # Outer compass bezel
    r_outer_out = hi * 0.445
    r_outer_in = hi * 0.408
    draw_beveled_ring(r_outer_out, r_outer_in, hi * 0.008)

    # Inner icon bezel
    r_inner_out = hi * 0.326
    r_inner_in = hi * 0.296
    draw_beveled_ring(r_inner_out, r_inner_in, hi * 0.007)

    # 4 cardinal compass pips (N, E, S, W) protruding cleanly from the outer ring
    pip_mask = Image.new("L", (hi, hi), 0)
    pip_dark = Image.new("RGBA", (hi, hi), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pip_dark)
    pm = ImageDraw.Draw(pip_mask)

    r_pip_center = (r_outer_out + r_outer_in) * 0.5
    pip_len = hi * 0.044
    pip_w = hi * 0.019
    dark_pad = hi * 0.007

    for deg in (0, 90, 180, 270):
        rad = math.radians(deg)
        px_c = cx + math.cos(rad) * r_pip_center
        py_c = cy + math.sin(rad) * r_pip_center
        if deg in (90, 270):  # vertical pip (N/S)
            box = [px_c - pip_w, py_c - pip_len, px_c + pip_w, py_c + pip_len]
            dbox = [px_c - pip_w - dark_pad, py_c - pip_len - dark_pad, px_c + pip_w + dark_pad, py_c + pip_len + dark_pad]
        else:  # horizontal pip (E/W)
            box = [px_c - pip_len, py_c - pip_w, px_c + pip_len, py_c + pip_w]
            dbox = [px_c - pip_len - dark_pad, py_c - pip_w - dark_pad, px_c + pip_len + dark_pad, py_c + pip_w + dark_pad]
        rad_corner = int(pip_w)
        pd.rounded_rectangle(dbox, radius=rad_corner + int(dark_pad), fill=(16, 12, 8, 240))
        pm.rounded_rectangle(box, radius=rad_corner, fill=255)

    out = Image.alpha_composite(out, pip_dark)
    out = Image.alpha_composite(out, apply_mask(metal_bright, pip_mask))

    return out.resize((size, size), Image.Resampling.LANCZOS)


def gen_lure_ring_frame(size: int = 128) -> Image.Image:
    """Double-ring metallic bezel for the lure satellite leaving a clear channel for ring-swipe.tga."""
    hi = size * SS
    cx = (hi - 1) / 2.0
    cy = (hi - 1) / 2.0

    # Neutral light silver-gold so SetVertexColor can tint it cleanly
    metal = vertical_gradient_rgba(
        hi,
        hi,
        [
            (0.00, (255, 248, 232, 255)),
            (0.40, (220, 206, 178, 255)),
            (1.00, (142, 126, 98, 255)),
        ],
    )

    out = Image.new("RGBA", (hi, hi), (0, 0, 0, 0))

    def draw_band(r_out: float, r_in: float, dark_pad: float) -> None:
        nonlocal out
        dark = Image.new("RGBA", (hi, hi), (0, 0, 0, 0))
        dd = ImageDraw.Draw(dark)
        dd.ellipse([cx - (r_out + dark_pad), cy - (r_out + dark_pad), cx + (r_out + dark_pad), cy + (r_out + dark_pad)], fill=(12, 10, 8, 235))
        hole = Image.new("L", (hi, hi), 255)
        hd = ImageDraw.Draw(hole)
        hd.ellipse([cx - (r_in - dark_pad), cy - (r_in - dark_pad), cx + (r_in - dark_pad), cy + (r_in - dark_pad)], fill=0)
        out = Image.alpha_composite(out, apply_mask(dark, hole))

        mask = Image.new("L", (hi, hi), 0)
        md = ImageDraw.Draw(mask)
        md.ellipse([cx - r_out, cy - r_out, cx + r_out, cy + r_out], fill=255)
        md.ellipse([cx - r_in, cy - r_in, cx + r_in, cy + r_in], fill=0)
        out = Image.alpha_composite(out, apply_mask(metal, mask))

    # Outer bezel (leaves 0.328..0.408 channel completely open for ring-swipe.tga)
    draw_band(hi * 0.460, hi * 0.408, hi * 0.012)
    # Inner icon bezel
    draw_band(hi * 0.328, hi * 0.285, hi * 0.010)

    return out.resize((size, size), Image.Resampling.LANCZOS)


def gen_ring_bridge(w: int = 128, h: int = 64) -> Image.Image:
    """Metallic dark connector strut with subtle center glow line linking main button and lure."""
    hw, hh = w * SS, h * SS
    out = Image.new("RGBA", (hw, hh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(out)

    top = int(hh * 0.22)
    bot = int(hh * 0.78)
    # Dark body with vertical shading
    body = vertical_gradient_rgba(
        hw,
        hh,
        [
            (0.00, (12, 10, 8, 0)),
            (0.20, (18, 15, 12, 210)),
            (0.32, (82, 70, 52, 235)),
            (0.50, (28, 23, 18, 240)),
            (0.68, (64, 54, 40, 235)),
            (0.80, (14, 11, 8, 210)),
            (1.00, (10, 8, 6, 0)),
        ],
    )
    mask = Image.new("L", (hw, hh), 0)
    md = ImageDraw.Draw(mask)
    md.rectangle([0, top, hw - 1, bot], fill=255)
    out = Image.alpha_composite(out, apply_mask(body, mask))

    # Subtle glowing center seam
    mid_y = hh // 2
    draw = ImageDraw.Draw(out)
    draw.rectangle([0, mid_y - int(hh * 0.045), hw - 1, mid_y + int(hh * 0.045)], fill=(215, 190, 130, 95))

    # Soft horizontal fade at extreme edges so it tucks cleanly under both frames
    px = out.load()
    fade = int(hw * 0.12)
    for x in range(hw):
        f = 1.0
        if x < fade:
            f = x / max(1, fade)
        elif x > hw - 1 - fade:
            f = (hw - 1 - x) / max(1, fade)
        if f < 1.0:
            for y in range(hh):
                r, g, b, a = px[x, y]
                px[x, y] = (r, g, b, int(a * f))

    return out.resize((w, h), Image.Resampling.LANCZOS)


def gen_pill_slices() -> tuple[Image.Image, Image.Image, Image.Image]:
    """3-slice fully rounded capsule pill (left 32x64, mid 32x64, right 32x64) like VeinAndBloom's status pill."""
    w_full, h_full = 96, 64
    hw, hh = w_full * SS, h_full * SS
    pad_y = int(hh * 0.08)
    pad_x = int(hh * 0.08)
    radius = (hh - 2 * pad_y) // 2

    canvas = Image.new("RGBA", (hw, hh), (0, 0, 0, 0))

    # Soft drop shadow
    shadow = Image.new("RGBA", (hw, hh), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle([pad_x, pad_y + 2 * SS, hw - 1 - pad_x, hh - 1 - pad_y + 2 * SS], radius=radius, fill=(0, 0, 0, 140))
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=3 * SS))
    canvas = Image.alpha_composite(canvas, shadow)

    # Outer dark border
    outer = Image.new("RGBA", (hw, hh), (0, 0, 0, 0))
    od = ImageDraw.Draw(outer)
    od.rounded_rectangle([pad_x, pad_y, hw - 1 - pad_x, hh - 1 - pad_y], radius=radius, fill=(14, 11, 8, 240))
    canvas = Image.alpha_composite(canvas, outer)

    # Metallic bevel border
    inset1 = int(hh * 0.035)
    metal = vertical_gradient_rgba(
        hw,
        hh,
        [
            (0.00, (206, 182, 136, 255)),
            (0.45, (142, 118, 80, 255)),
            (1.00, (86, 68, 44, 255)),
        ],
    )
    m_mask = Image.new("L", (hw, hh), 0)
    md = ImageDraw.Draw(m_mask)
    md.rounded_rectangle(
        [pad_x + inset1, pad_y + inset1, hw - 1 - pad_x - inset1, hh - 1 - pad_y - inset1],
        radius=max(1, radius - inset1),
        fill=255,
    )
    canvas = Image.alpha_composite(canvas, apply_mask(metal, m_mask))

    # Dark inner recessed fill
    inset2 = int(hh * 0.085)
    fill = vertical_gradient_rgba(
        hw,
        hh,
        [
            (0.00, (14, 11, 9, 232)),
            (0.35, (20, 16, 12, 228)),
            (1.00, (10, 8, 6, 238)),
        ],
    )
    f_mask = Image.new("L", (hw, hh), 0)
    fd = ImageDraw.Draw(f_mask)
    fd.rounded_rectangle(
        [pad_x + inset2, pad_y + inset2, hw - 1 - pad_x - inset2, hh - 1 - pad_y - inset2],
        radius=max(1, radius - inset2),
        fill=255,
    )
    canvas = Image.alpha_composite(canvas, apply_mask(fill, f_mask))

    # Subtle top inner highlight
    hl = Image.new("RGBA", (hw, hh), (0, 0, 0, 0))
    hd = ImageDraw.Draw(hl)
    hd.rounded_rectangle(
        [pad_x + inset2 + SS, pad_y + inset2 + SS, hw - 1 - pad_x - inset2 - SS, hh - 1 - pad_y - inset2 - SS],
        radius=max(1, radius - inset2 - SS),
        outline=(255, 240, 210, 28),
        width=max(1, SS),
    )
    canvas = Image.alpha_composite(canvas, hl)

    full = canvas.resize((w_full, h_full), Image.Resampling.LANCZOS)
    left = full.crop((0, 0, 32, 64))
    mid = full.crop((32, 0, 64, 64))
    right = full.crop((64, 0, 96, 64))
    return left, mid, right


def gen_bar_panel_slices() -> tuple[Image.Image, Image.Image, Image.Image]:
    """3-slice modern rounded metallic HUD panel for the 'bar' style (left 64x128, mid 32x128, right 64x128)."""
    w_full, h_full = 160, 128
    hw, hh = w_full * SS, h_full * SS
    pad = int(hh * 0.08)
    radius = int(hh * 0.16)

    canvas = Image.new("RGBA", (hw, hh), (0, 0, 0, 0))

    # Soft outer shadow
    shadow = Image.new("RGBA", (hw, hh), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle([pad, pad + 2 * SS, hw - 1 - pad, hh - 1 - pad + 2 * SS], radius=radius, fill=(0, 0, 0, 155))
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=4 * SS))
    canvas = Image.alpha_composite(canvas, shadow)

    # Outer dark outline
    outer = Image.new("RGBA", (hw, hh), (0, 0, 0, 0))
    od = ImageDraw.Draw(outer)
    od.rounded_rectangle([pad, pad, hw - 1 - pad, hh - 1 - pad], radius=radius, fill=(10, 8, 6, 245))
    canvas = Image.alpha_composite(canvas, outer)

    # Metallic frame bezel
    inset1 = int(hh * 0.025)
    metal = vertical_gradient_rgba(
        hw,
        hh,
        [
            (0.00, (226, 198, 146, 255)),
            (0.25, (176, 146, 98, 255)),
            (0.75, (118, 94, 60, 255)),
            (1.00, (86, 68, 42, 255)),
        ],
    )
    m_mask = Image.new("L", (hw, hh), 0)
    md = ImageDraw.Draw(m_mask)
    md.rounded_rectangle(
        [pad + inset1, pad + inset1, hw - 1 - pad - inset1, hh - 1 - pad - inset1],
        radius=max(1, radius - inset1),
        fill=255,
    )
    canvas = Image.alpha_composite(canvas, apply_mask(metal, m_mask))

    # Inner dark bevel line
    inset2 = int(hh * 0.055)
    inner_dark = Image.new("RGBA", (hw, hh), (0, 0, 0, 0))
    idd = ImageDraw.Draw(inner_dark)
    idd.rounded_rectangle(
        [pad + inset2, pad + inset2, hw - 1 - pad - inset2, hh - 1 - pad - inset2],
        radius=max(1, radius - inset2),
        fill=(8, 6, 5, 250),
    )
    canvas = Image.alpha_composite(canvas, inner_dark)

    # Panel dark leather/obsidian gradient background
    inset3 = int(hh * 0.072)
    bg = vertical_gradient_rgba(
        hw,
        hh,
        [
            (0.00, (36, 28, 20, 240)),
            (0.30, (24, 18, 13, 242)),
            (1.00, (14, 10, 7, 246)),
        ],
    )
    bg_mask = Image.new("L", (hw, hh), 0)
    bd = ImageDraw.Draw(bg_mask)
    bd.rounded_rectangle(
        [pad + inset3, pad + inset3, hw - 1 - pad - inset3, hh - 1 - pad - inset3],
        radius=max(1, radius - inset3),
        fill=255,
    )
    canvas = Image.alpha_composite(canvas, apply_mask(bg, bg_mask))

    # Subtle top interior gloss line
    gloss = Image.new("RGBA", (hw, hh), (0, 0, 0, 0))
    gd = ImageDraw.Draw(gloss)
    gd.line(
        [(pad + radius, pad + inset3 + SS), (hw - 1 - pad - radius, pad + inset3 + SS)],
        fill=(255, 244, 216, 48),
        width=max(2, SS),
    )
    canvas = Image.alpha_composite(canvas, gloss)

    full = canvas.resize((w_full, h_full), Image.Resampling.LANCZOS)
    left = full.crop((0, 0, 64, 128))
    mid = full.crop((64, 0, 96, 128))
    right = full.crop((96, 0, 160, 128))
    return left, mid, right


def gen_slot_frame(size: int = 128) -> Image.Image:
    """Beveled metallic rounded-square icon frame with subtle corner rivets and inner vignette."""
    hi = size * SS
    pad = int(hi * 0.04)
    radius = int(hi * 0.14)

    out = Image.new("RGBA", (hi, hi), (0, 0, 0, 0))

    # 1) Outer dark border
    outer = Image.new("RGBA", (hi, hi), (0, 0, 0, 0))
    od = ImageDraw.Draw(outer)
    od.rounded_rectangle([pad, pad, hi - 1 - pad, hi - 1 - pad], radius=radius, fill=(12, 9, 7, 245))
    inner_cut = int(hi * 0.115)
    hole = Image.new("L", (hi, hi), 255)
    hd = ImageDraw.Draw(hole)
    hd.rounded_rectangle(
        [inner_cut, inner_cut, hi - 1 - inner_cut, hi - 1 - inner_cut],
        radius=max(1, radius - (inner_cut - pad)),
        fill=0,
    )
    out = Image.alpha_composite(out, apply_mask(outer, hole))

    # 2) Metallic gold-bronze bevel body
    inset1 = pad + int(hi * 0.018)
    inset2 = inner_cut - int(hi * 0.012)
    metal = vertical_gradient_rgba(
        hi,
        hi,
        [
            (0.00, (242, 218, 168, 255)),
            (0.35, (194, 164, 112, 255)),
            (0.75, (132, 106, 68, 255)),
            (1.00, (98, 76, 46, 255)),
        ],
    )
    m_mask = Image.new("L", (hi, hi), 0)
    md = ImageDraw.Draw(m_mask)
    md.rounded_rectangle([inset1, inset1, hi - 1 - inset1, hi - 1 - inset1], radius=max(1, radius - (inset1 - pad)), fill=255)
    md.rounded_rectangle([inset2, inset2, hi - 1 - inset2, hi - 1 - inset2], radius=max(1, radius - (inset2 - pad)), fill=0)
    out = Image.alpha_composite(out, apply_mask(metal, m_mask))

    # 3) Specular highlight on top edge of bezel
    spec = Image.new("RGBA", (hi, hi), (0, 0, 0, 0))
    sd = ImageDraw.Draw(spec)
    mid_in = (inset1 + inset2) // 2
    sd.rounded_rectangle(
        [mid_in, mid_in, hi - 1 - mid_in, hi - 1 - mid_in],
        radius=max(1, radius - (mid_in - pad)),
        outline=(255, 246, 220, 95),
        width=max(2, SS),
    )
    out = Image.alpha_composite(out, spec)

    # 4) Subtle inner vignette along the icon edge for depth
    vig = Image.new("RGBA", (hi, hi), (0, 0, 0, 0))
    vd = ImageDraw.Draw(vig)
    vd.rounded_rectangle(
        [inner_cut, inner_cut, hi - 1 - inner_cut, hi - 1 - inner_cut],
        radius=max(1, radius - (inner_cut - pad)),
        outline=(0, 0, 0, 120),
        width=int(hi * 0.03),
    )
    vig = vig.filter(ImageFilter.GaussianBlur(radius=2 * SS))
    # Clip vignette inside the icon window
    win_mask = Image.new("L", (hi, hi), 0)
    wd = ImageDraw.Draw(win_mask)
    wd.rounded_rectangle(
        [inner_cut, inner_cut, hi - 1 - inner_cut, hi - 1 - inner_cut],
        radius=max(1, radius - (inner_cut - pad)),
        fill=255,
    )
    out = Image.alpha_composite(out, apply_mask(vig, win_mask))

    return out.resize((size, size), Image.Resampling.LANCZOS)


def gen_bar_track(w: int = 128, h: int = 32) -> Image.Image:
    """Recessed dark rounded bar track with subtle metallic rim."""
    hw, hh = w * SS, h * SS
    r = hh // 3
    out = Image.new("RGBA", (hw, hh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(out)
    # Outer subtle bronze border
    draw.rounded_rectangle([0, 0, hw - 1, hh - 1], radius=r, fill=(84, 68, 46, 210))
    # Inner dark trough
    inset = max(2, SS * 2)
    draw.rounded_rectangle([inset, inset, hw - 1 - inset, hh - 1 - inset], radius=max(1, r - inset), fill=(8, 6, 5, 225))
    # Subtle top inner shadow
    draw.line([(r, inset + SS), (hw - 1 - r, inset + SS)], fill=(0, 0, 0, 140), width=max(2, SS * 2))
    return out.resize((w, h), Image.Resampling.LANCZOS)


def gen_bar_fill(w: int = 128, h: int = 32) -> Image.Image:
    """Glossy 3D neutral status-bar fill texture (colored by SetStatusBarColor / SetGradient)."""
    img = vertical_gradient_rgba(
        w,
        h,
        [
            (0.00, (255, 255, 255, 255)),
            (0.22, (242, 242, 242, 255)),
            (0.48, (224, 224, 224, 255)),
            (0.52, (198, 198, 198, 255)),
            (0.88, (176, 176, 176, 255)),
            (1.00, (148, 148, 148, 255)),
        ],
    )
    return img


def gen_scrim_bottom(size: int = 64) -> Image.Image:
    """Smooth vertical dark gradient scrim for high-contrast lure timer text."""
    return vertical_gradient_rgba(
        size,
        size,
        [
            (0.00, (0, 0, 0, 0)),
            (0.35, (0, 0, 0, 110)),
            (0.75, (0, 0, 0, 200)),
            (1.00, (0, 0, 0, 225)),
        ],
    )


def render_preview(out_path: Path) -> None:
    """Compose a mock preview showing all three styles on a dark textured background."""
    bg = Image.new("RGBA", (540, 210), (28, 20, 12, 255))
    draw = ImageDraw.Draw(bg)
    # Subtle background ground texture
    for y in range(0, 210, 4):
        shade = 22 + int(8 * math.sin(y * 0.15))
        draw.line([(0, y), (540, y)], fill=(shade + 6, shade, shade - 6, 255), width=4)

    def load(name: str) -> Image.Image:
        return Image.open(MEDIA_DIR / name).convert("RGBA")

    def paste_tinted(dst: Image.Image, src: Image.Image, xy: tuple[int, int], rgb: tuple[int, int, int], alpha_scale: float = 1.0) -> None:
        r, g, b, a = src.split()
        r = r.point(lambda v: int(v * rgb[0] / 255))
        g = g.point(lambda v: int(v * rgb[1] / 255))
        b = b.point(lambda v: int(v * rgb[2] / 255))
        a = a.point(lambda v: int(v * alpha_scale))
        dst.alpha_composite(Image.merge("RGBA", (r, g, b, a)), xy)

    def draw_pill(dst: Image.Image, cx: int, cy: int, w: int, h: int, text: str, text_rgb: tuple[int, int, int]) -> None:
        cap = h // 2
        left = load("pill-left.tga").resize((cap, h), Image.Resampling.LANCZOS)
        right = load("pill-right.tga").resize((cap, h), Image.Resampling.LANCZOS)
        mid_w = max(1, w - 2 * cap)
        mid = load("pill-mid.tga").resize((mid_w, h), Image.Resampling.LANCZOS)
        x0, y0 = cx - w // 2, cy - h // 2
        dst.alpha_composite(left, (x0, y0))
        dst.alpha_composite(mid, (x0 + cap, y0))
        dst.alpha_composite(right, (x0 + cap + mid_w, y0))
        d = ImageDraw.Draw(dst)
        d.text((cx, cy), text, fill=text_rgb + (255,), anchor="mm")

    # Mock circular bobber icon (deep ocean blue + silver hook shape)
    def mock_icon(sz: int, base_rgb: tuple[int, int, int], accent: tuple[int, int, int]) -> Image.Image:
        im = Image.new("RGBA", (sz, sz), base_rgb + (255,))
        d = ImageDraw.Draw(im)
        d.ellipse([sz * 0.15, sz * 0.15, sz * 0.85, sz * 0.85], fill=accent + (255,))
        d.ellipse([sz * 0.30, sz * 0.30, sz * 0.70, sz * 0.70], fill=(240, 220, 175, 255))
        return im

    # --- 1) RING STYLE (left) ---
    rx, ry = 76, 86
    glow = load("glow-radial.tga").resize((112, 112), Image.Resampling.LANCZOS)
    paste_tinted(bg, glow, (rx - 56, ry - 56), (127, 224, 138), 0.38)

    # Bridge to lure
    bridge = load("ring-bridge.tga").resize((40, 18), Image.Resampling.LANCZOS)
    bg.alpha_composite(bridge, (rx + 18, ry - 9))

    # Main medallion (72x72)
    track = load("ring-track.tga").resize((72, 72), Image.Resampling.LANCZOS)
    bg.alpha_composite(track, (rx - 36, ry - 36))
    swipe = load("ring-swipe.tga").resize((72, 72), Image.Resampling.LANCZOS)
    # Clip swipe to ~65% arc for preview
    arc_mask = Image.new("L", (72, 72), 0)
    ImageDraw.Draw(arc_mask).pieslice([0, 0, 71, 71], start=-90, end=145, fill=255)
    paste_tinted(bg, apply_mask(swipe, arc_mask), (rx - 36, ry - 36), (127, 224, 138), 0.95)

    ic = mock_icon(44, (18, 14, 34), (165, 85, 95))
    mask = load("ring-mask.tga").resize((44, 44), Image.Resampling.LANCZOS).getchannel("A")
    bg.alpha_composite(apply_mask(ic, mask), (rx - 22, ry - 22))
    frame = load("ring-frame.tga").resize((72, 72), Image.Resampling.LANCZOS)
    bg.alpha_composite(frame, (rx - 36, ry - 36))

    # Lure satellite (34x34)
    lx, ly = rx + 56, ry
    lure_ic = mock_icon(24, (90, 20, 130), (235, 130, 245))
    lmask = load("ring-mask.tga").resize((24, 24), Image.Resampling.LANCZOS).getchannel("A")
    bg.alpha_composite(apply_mask(lure_ic, lmask), (lx - 12, ly - 12))
    lframe = load("lure-ring-frame.tga").resize((34, 34), Image.Resampling.LANCZOS)
    paste_tinted(bg, lframe, (lx - 17, ly - 17), (127, 224, 138), 1.0)
    draw_pill(bg, lx, ly + 25, 36, 16, "8m", (127, 224, 138))
    draw_pill(bg, rx, ry + 54, 96, 22, "<: recoger", (127, 224, 138))

    # --- 2) BAR STYLE (center-right top) ---
    bx, by, bw, bh = 225, 28, 276, 58
    cap_w = 29
    pl = load("bar-panel-left.tga").resize((cap_w, bh), Image.Resampling.LANCZOS)
    pr = load("bar-panel-right.tga").resize((cap_w, bh), Image.Resampling.LANCZOS)
    pm = load("bar-panel-mid.tga").resize((bw - 2 * cap_w, bh), Image.Resampling.LANCZOS)
    bg.alpha_composite(pl, (bx, by))
    bg.alpha_composite(pm, (bx + cap_w, by))
    bg.alpha_composite(pr, (bx + bw - cap_w, by))

    slot = load("slot-frame.tga").resize((42, 42), Image.Resampling.LANCZOS)
    bg.alpha_composite(mock_icon(34, (18, 14, 34), (165, 85, 95)), (bx + 12, by + 12))
    bg.alpha_composite(slot, (bx + 8, by + 8))

    bg.alpha_composite(mock_icon(34, (90, 20, 130), (235, 130, 245)), (bx + bw - 46, by + 12))
    scrim = load("scrim-bottom.tga").resize((34, 14), Image.Resampling.LANCZOS)
    bg.alpha_composite(scrim, (bx + bw - 46, by + 32))
    bg.alpha_composite(slot, (bx + bw - 50, by + 8))
    d = ImageDraw.Draw(bg)
    d.text((bx + bw - 29, by + 39), "8m", fill=(127, 224, 138, 255), anchor="mm")
    d.text((bx + 58, by + 15), "<: recoger", fill=(127, 224, 138, 255), anchor="lm")
    d.text((bx + bw - 58, by + 15), "21s", fill=(245, 235, 214, 255), anchor="rm")

    # Cast bar + lure bar
    btrack = load("bar-track.tga").resize((bw - 116, 11), Image.Resampling.LANCZOS)
    bfill = load("bar-fill.tga").resize((int((bw - 120) * 0.68), 7), Image.Resampling.LANCZOS)
    bg.alpha_composite(btrack, (bx + 58, by + 25))
    paste_tinted(bg, bfill, (bx + 60, by + 27), (127, 224, 138), 1.0)

    ltrack = load("bar-track.tga").resize((bw - 116, 6), Image.Resampling.LANCZOS)
    lfill = load("bar-fill.tga").resize((int((bw - 120) * 0.78), 4), Image.Resampling.LANCZOS)
    bg.alpha_composite(ltrack, (bx + 58, by + 40))
    paste_tinted(bg, lfill, (bx + 60, by + 41), (226, 184, 74), 1.0)

    # --- 3) SQUARE STYLE (center-right bottom) ---
    sx, sy = 310, 112
    sq_glow = load("glow-rect.tga").resize((76, 76), Image.Resampling.LANCZOS)
    paste_tinted(bg, sq_glow, (sx - 12, sy - 12), (127, 224, 138), 0.32)
    bg.alpha_composite(load("ring-bridge.tga").resize((24, 14), Image.Resampling.LANCZOS), (sx + 44, sy + 20))

    bg.alpha_composite(mock_icon(42, (18, 14, 34), (165, 85, 95)), (sx + 5, sy + 5))
    bg.alpha_composite(load("slot-frame.tga").resize((52, 52), Image.Resampling.LANCZOS), (sx, sy))
    bg.alpha_composite(load("bar-track.tga").resize((50, 7), Image.Resampling.LANCZOS), (sx + 1, sy + 54))
    paste_tinted(bg, load("bar-fill.tga").resize((34, 5), Image.Resampling.LANCZOS), (sx + 2, sy + 55), (127, 224, 138), 1.0)

    lsx, lsy = sx + 62, sy + 14
    bg.alpha_composite(mock_icon(30, (90, 20, 130), (235, 130, 245)), (lsx + 4, lsy + 4))
    bg.alpha_composite(load("scrim-bottom.tga").resize((30, 13), Image.Resampling.LANCZOS), (lsx + 4, lsy + 21))
    bg.alpha_composite(load("slot-frame.tga").resize((38, 38), Image.Resampling.LANCZOS), (lsx, lsy))
    d.text((lsx + 19, lsy + 28), "7m", fill=(127, 224, 138, 255), anchor="mm")
    bg.alpha_composite(load("bar-track.tga").resize((36, 7), Image.Resampling.LANCZOS), (lsx + 1, lsy + 40))
    paste_tinted(bg, load("bar-fill.tga").resize((26, 5), Image.Resampling.LANCZOS), (lsx + 2, lsy + 41), (226, 184, 74), 1.0)

    draw_pill(bg, sx + 26, sy + 76, 94, 22, "<: recoger", (127, 224, 138))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    bg.save(out_path, format="PNG")


def gen_minimap_icon() -> Image.Image:
    """El corcho del logotipo, solo y grande: el botón del minimapa mide 20 píxeles."""
    with Image.open(ROOT / "docs" / "img" / "logo.png") as logo:
        return logo.convert("RGBA").crop((85, 75, 305, 295)).resize((32, 32), Image.LANCZOS)


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate FishForever custom TGA UI textures.")
    parser.add_argument("--preview", type=Path, help="Optional PNG path for a composite preview.")
    args = parser.parse_args()

    save_tga(gen_glow_radial(), "glow-radial.tga")
    save_tga(gen_glow_rect(), "glow-rect.tga")
    save_tga(gen_ring_mask(), "ring-mask.tga")
    save_tga(gen_ring_track(), "ring-track.tga")
    save_tga(gen_ring_swipe(), "ring-swipe.tga")
    save_tga(gen_ring_frame(), "ring-frame.tga")
    save_tga(gen_lure_ring_frame(), "lure-ring-frame.tga")
    save_tga(gen_ring_bridge(), "ring-bridge.tga")

    pl, pm, pr = gen_pill_slices()
    save_tga(pl, "pill-left.tga")
    save_tga(pm, "pill-mid.tga")
    save_tga(pr, "pill-right.tga")

    bpl, bpm, bpr = gen_bar_panel_slices()
    save_tga(bpl, "bar-panel-left.tga")
    save_tga(bpm, "bar-panel-mid.tga")
    save_tga(bpr, "bar-panel-right.tga")

    save_tga(gen_slot_frame(), "slot-frame.tga")
    save_tga(gen_bar_track(), "bar-track.tga")
    save_tga(gen_bar_fill(), "bar-fill.tga")
    save_tga(gen_scrim_bottom(), "scrim-bottom.tga")

    save_tga(gen_minimap_icon(), "MinimapIcon.tga")

    print(f"Generated 18 TGA textures in {MEDIA_DIR}")
    if args.preview:
        render_preview(args.preview)
        print(f"Rendered preview to {args.preview}")


if __name__ == "__main__":
    main()
