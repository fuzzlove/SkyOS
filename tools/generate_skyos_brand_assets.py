#!/usr/bin/env python3
from __future__ import annotations

import json
import math
import shutil
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parents[1]
BRAND = ROOT / "Branding" / "SKYOS"
IOS_APPICON = BRAND / "exports" / "xcode" / "AppIcon.appiconset"
IOS_BRAND = BRAND / "exports" / "xcode" / "SKYOSBrandMark.imageset"
APP_RESOURCE_DIR = ROOT / "NewOSRuntime"
MAC_ICONSET = BRAND / "exports" / "macos" / "SKYOS-iconset"
FAVICONS = BRAND / "exports" / "favicons"
IOS_EXPORTS = BRAND / "exports" / "ios"
SPLASH = BRAND / "exports" / "splash"
CONCEPTS = BRAND / "concepts"
MASTERS = BRAND / "masters"


PALETTE = {
    "midnight": "#071426",
    "navy": "#0B1D35",
    "slate": "#172B49",
    "sky": "#53B8FF",
    "silver": "#DDE8F6",
    "white": "#F8FBFF",
}


def ensure_dirs() -> None:
    for path in [BRAND, IOS_APPICON, IOS_BRAND, MAC_ICONSET, FAVICONS, IOS_EXPORTS, SPLASH, CONCEPTS, MASTERS]:
        path.mkdir(parents=True, exist_ok=True)


def hex_rgb(value: str) -> tuple[int, int, int]:
    value = value.lstrip("#")
    return tuple(int(value[index:index + 2], 16) for index in (0, 2, 4))


def lerp(a: int, b: int, t: float) -> int:
    return round(a + (b - a) * t)


def gradient(size: int, dark: bool = False, monochrome: bool = False) -> Image.Image:
    image = Image.new("RGBA", (size, size))
    draw = ImageDraw.Draw(image)
    top = hex_rgb("#040B16" if dark else PALETTE["midnight"])
    mid = hex_rgb("#0E2746" if not monochrome else "#1E2733")
    bottom = hex_rgb("#1A3659" if not monochrome else "#E8EDF4")
    for y in range(size):
        t = y / max(size - 1, 1)
        if t < 0.58:
            local = t / 0.58
            color = tuple(lerp(top[i], mid[i], local) for i in range(3))
        else:
            local = (t - 0.58) / 0.42
            color = tuple(lerp(mid[i], bottom[i], local) for i in range(3))
        draw.line([(0, y), (size, y)], fill=color + (255,))
    return image


def rounded_mask(size: int, radius_ratio: float = 0.223) -> Image.Image:
    scale = 4
    mask = Image.new("L", (size * scale, size * scale), 0)
    draw = ImageDraw.Draw(mask)
    radius = round(size * radius_ratio * scale)
    draw.rounded_rectangle([0, 0, size * scale - 1, size * scale - 1], radius=radius, fill=255)
    return mask.resize((size, size), Image.Resampling.LANCZOS)


def bezier(points: list[tuple[float, float]], steps: int = 180) -> list[tuple[float, float]]:
    if len(points) != 4:
        raise ValueError("cubic bezier requires four points")
    out: list[tuple[float, float]] = []
    for index in range(steps + 1):
        t = index / steps
        mt = 1 - t
        x = (
            mt ** 3 * points[0][0]
            + 3 * mt ** 2 * t * points[1][0]
            + 3 * mt * t ** 2 * points[2][0]
            + t ** 3 * points[3][0]
        )
        y = (
            mt ** 3 * points[0][1]
            + 3 * mt ** 2 * t * points[1][1]
            + 3 * mt * t ** 2 * points[2][1]
            + t ** 3 * points[3][1]
        )
        out.append((x, y))
    return out


def s_points(size: int) -> list[tuple[float, float]]:
    s = size
    return (
        bezier([(0.65 * s, 0.28 * s), (0.50 * s, 0.19 * s), (0.34 * s, 0.28 * s), (0.37 * s, 0.41 * s)], 110)
        + bezier([(0.37 * s, 0.41 * s), (0.40 * s, 0.54 * s), (0.66 * s, 0.48 * s), (0.66 * s, 0.61 * s)], 110)
        + bezier([(0.66 * s, 0.61 * s), (0.65 * s, 0.77 * s), (0.42 * s, 0.80 * s), (0.32 * s, 0.69 * s)], 110)
    )


def stroke(draw: ImageDraw.ImageDraw, points: list[tuple[float, float]], fill: tuple[int, int, int, int], width: int) -> None:
    if len(points) < 2:
        return
    draw.line(points, fill=fill, width=width)
    radius = width / 2
    step = max(1, len(points) // 96)
    for x, y in points[::step]:
        draw.ellipse([x - radius, y - radius, x + radius, y + radius], fill=fill)
    for x, y in (points[0], points[-1]):
        draw.ellipse([x - radius, y - radius, x + radius, y + radius], fill=fill)


def draw_icon(size: int, variant: str = "primary", rounded: bool = True) -> Image.Image:
    monochrome = variant == "monochrome"
    dark = variant == "dark"
    image = gradient(size, dark=dark, monochrome=monochrome)
    draw = ImageDraw.Draw(image, "RGBA")

    # Horizon, atmosphere, and altitude bands.
    atmosphere = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ad = ImageDraw.Draw(atmosphere, "RGBA")
    horizon_y = int(size * 0.68)
    for offset, alpha in [(0, 54), (18, 28), (36, 16)]:
        bbox = [-size * 0.16, horizon_y - size * 0.22 + offset, size * 1.16, horizon_y + size * 0.32 + offset]
        color = (255, 255, 255, alpha) if monochrome else (83, 184, 255, alpha)
        ad.arc(bbox, 196, 344, fill=color, width=max(1, size // 58))
    ad.polygon(
        [(0, size), (size, size), (size, int(size * 0.74)), (0, int(size * 0.80))],
        fill=(255, 255, 255, 10 if not monochrome else 34),
    )
    image.alpha_composite(atmosphere)

    # Subtle navigation points.
    nav = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    nd = ImageDraw.Draw(nav, "RGBA")
    for x, y, r, alpha in [
        (0.22, 0.30, 0.012, 74),
        (0.78, 0.36, 0.010, 62),
        (0.30, 0.79, 0.009, 52),
        (0.74, 0.76, 0.008, 46),
    ]:
        fill = (255, 255, 255, alpha)
        nd.ellipse([(x - r) * size, (y - r) * size, (x + r) * size, (y + r) * size], fill=fill)
    image.alpha_composite(nav)

    path = s_points(size)
    width = max(5, int(size * 0.112))
    shadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    stroke(sd, [(x + size * 0.012, y + size * 0.018) for x, y in path], (0, 0, 0, 86), width)
    shadow = shadow.filter(ImageFilter.GaussianBlur(max(2, size * 0.016)))
    image.alpha_composite(shadow)

    underlay = (14, 43, 76, 255) if not monochrome else (46, 58, 75, 255)
    stroke(draw, path, underlay, width + max(2, size // 64))
    if monochrome:
        stroke(draw, path, (248, 251, 255, 255), width)
    else:
        # Split the mark into silver top and sky lower stroke for material depth.
        halfway = len(path) // 2
        stroke(draw, path[: halfway + 1], (244, 249, 255, 255), width)
        stroke(draw, path[halfway:], (99, 194, 255, 255), width)
        stroke(draw, path, (255, 255, 255, 96), max(1, size // 34))

    # Inner aperture makes the mark read as an S at small sizes.
    cut_width = max(2, int(size * 0.042))
    aperture = [(0.39 * size, 0.50 * size), (0.50 * size, 0.53 * size), (0.62 * size, 0.51 * size)]
    stroke(draw, aperture, (7, 20, 38, 190), cut_width)

    # Premium glass highlight and edge polish.
    polish = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    pd = ImageDraw.Draw(polish, "RGBA")
    pd.arc([size * 0.15, size * 0.10, size * 0.85, size * 0.54], 202, 338, fill=(255, 255, 255, 24), width=max(1, size // 52))
    pd.rounded_rectangle(
        [size * 0.018, size * 0.018, size * 0.982, size * 0.982],
        radius=size * 0.223,
        outline=(255, 255, 255, 34),
        width=max(1, size // 64),
    )
    image.alpha_composite(polish)

    if rounded:
        out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        out.alpha_composite(image)
        out.putalpha(Image.composite(out.getchannel("A"), Image.new("L", (size, size), 0), rounded_mask(size)))
        return out
    return image


def draw_mark(size: int, variant: str = "primary") -> Image.Image:
    image = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image, "RGBA")
    path = s_points(size)
    width = max(5, int(size * 0.142))
    color = (248, 251, 255, 255) if variant != "dark" else (88, 185, 255, 255)
    stroke(draw, path, (7, 20, 38, 72), width + max(2, size // 55))
    stroke(draw, path, color, width)
    if variant == "primary":
        stroke(draw, path, (83, 184, 255, 170), max(1, size // 32))
    return image


def save_png(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    if image.mode == "RGBA" and image.getchannel("A").getextrema() == (255, 255):
        image = image.convert("RGB")
    image.save(path, "PNG", optimize=True)


def svg_master() -> str:
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024" role="img" aria-labelledby="title desc">
  <title id="title">SKYOS application icon</title>
  <desc id="desc">Premium rounded-square icon with a stylized S integrated with an atmospheric horizon.</desc>
  <defs>
    <linearGradient id="bg" x1="192" y1="48" x2="832" y2="976" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{PALETTE['midnight']}"/>
      <stop offset=".55" stop-color="{PALETTE['navy']}"/>
      <stop offset="1" stop-color="#1A3659"/>
    </linearGradient>
    <linearGradient id="sMark" x1="260" y1="148" x2="780" y2="876" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="{PALETTE['white']}"/>
      <stop offset=".44" stop-color="{PALETTE['silver']}"/>
      <stop offset="1" stop-color="{PALETTE['sky']}"/>
    </linearGradient>
    <filter id="softShadow" x="-20%" y="-20%" width="140%" height="140%">
      <feDropShadow dx="14" dy="20" stdDeviation="18" flood-color="#000814" flood-opacity=".42"/>
    </filter>
    <clipPath id="squircle">
      <rect x="0" y="0" width="1024" height="1024" rx="228" ry="228"/>
    </clipPath>
  </defs>
  <g clip-path="url(#squircle)">
    <rect width="1024" height="1024" fill="url(#bg)"/>
    <path d="M-96 776 C 188 612, 702 596, 1120 712" fill="none" stroke="#53B8FF" stroke-width="18" opacity=".38"/>
    <path d="M-64 820 C 208 652, 724 646, 1094 748" fill="none" stroke="#F8FBFF" stroke-width="10" opacity=".22"/>
    <path d="M0 768 L1024 718 L1024 1024 L0 1024 Z" fill="#F8FBFF" opacity=".08"/>
    <circle cx="225" cy="307" r="12" fill="#F8FBFF" opacity=".35"/>
    <circle cx="798" cy="368" r="10" fill="#F8FBFF" opacity=".28"/>
    <circle cx="762" cy="778" r="8" fill="#F8FBFF" opacity=".22"/>
    <path filter="url(#softShadow)" d="M707 246 C502 123 266 229 318 399 C358 570 736 450 719 625 C697 853 383 890 259 717" fill="none" stroke="#0E2B4C" stroke-width="166" stroke-linecap="round" stroke-linejoin="round"/>
    <path d="M707 246 C502 123 266 229 318 399 C358 570 736 450 719 625 C697 853 383 890 259 717" fill="none" stroke="url(#sMark)" stroke-width="146" stroke-linecap="round" stroke-linejoin="round"/>
    <path d="M707 246 C502 123 266 229 318 399 C358 570 736 450 719 625 C697 853 383 890 259 717" fill="none" stroke="#FFFFFF" stroke-width="30" stroke-linecap="round" stroke-linejoin="round" opacity=".42"/>
    <path d="M380 502 C500 543 654 512 654 512" fill="none" stroke="#071426" stroke-width="54" stroke-linecap="round" opacity=".82"/>
    <path d="M126 84 C 310 24, 710 42, 898 178" fill="none" stroke="#FFFFFF" stroke-width="20" opacity=".16"/>
    <rect x="10" y="10" width="1004" height="1004" rx="222" fill="none" stroke="#FFFFFF" stroke-width="14" opacity=".13"/>
  </g>
</svg>
"""


def concept_svg(name: str, description: str, body: str) -> str:
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <title>SKYOS concept: {name}</title>
  <desc>{description}</desc>
  <rect width="1024" height="1024" rx="228" fill="#071426"/>
  {body}
</svg>
"""


def write_svg_files() -> None:
    (MASTERS / "skyos-icon-master.svg").write_text(svg_master(), encoding="utf-8")
    (MASTERS / "skyos-splash-mark.svg").write_text(
        """<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024"><path d="M707 246 C502 123 266 229 318 399 C358 570 736 450 719 625 C697 853 383 890 259 717" fill="none" stroke="#F8FBFF" stroke-width="146" stroke-linecap="round" stroke-linejoin="round"/><path d="M707 246 C502 123 266 229 318 399 C358 570 736 450 719 625 C697 853 383 890 259 717" fill="none" stroke="#53B8FF" stroke-width="30" stroke-linecap="round" stroke-linejoin="round" opacity=".7"/></svg>\n""",
        encoding="utf-8",
    )
    concepts = {
        "concept-01-horizon-s.svg": concept_svg(
            "Horizon S",
            "Selected concept. A calm premium S mark crossing a sky horizon.",
            '<path d="M-80 762 C220 604 740 596 1110 724" fill="none" stroke="#53B8FF" stroke-width="18" opacity=".45"/><path d="M707 246 C502 123 266 229 318 399 C358 570 736 450 719 625 C697 853 383 890 259 717" fill="none" stroke="#F8FBFF" stroke-width="146" stroke-linecap="round" stroke-linejoin="round"/><path d="M707 246 C502 123 266 229 318 399 C358 570 736 450 719 625 C697 853 383 890 259 717" fill="none" stroke="#53B8FF" stroke-width="36" stroke-linecap="round" opacity=".65"/>',
        ),
        "concept-02-navigation-orbit.svg": concept_svg(
            "Navigation Orbit",
            "More literal navigation ring system; rejected as less distinctive at small sizes.",
            '<circle cx="512" cy="512" r="300" fill="none" stroke="#53B8FF" stroke-width="32" opacity=".55"/><path d="M702 292 C486 190 326 284 358 420 C396 578 690 484 682 632 C672 812 412 824 304 690" fill="none" stroke="#F8FBFF" stroke-width="122" stroke-linecap="round"/><circle cx="740" cy="284" r="30" fill="#DDE8F6"/>',
        ),
        "concept-03-atmospheric-peak.svg": concept_svg(
            "Atmospheric Peak",
            "Altitude-inspired peak; rejected because it reads less directly as SKYOS.",
            '<path d="M204 720 L512 242 L820 720 Z" fill="none" stroke="#F8FBFF" stroke-width="118" stroke-linejoin="round"/><path d="M250 718 C430 624 632 624 776 718" fill="none" stroke="#53B8FF" stroke-width="30" opacity=".75"/><path d="M512 242 L512 720" stroke="#0B1D35" stroke-width="52" opacity=".82"/>',
        ),
    }
    for filename, contents in concepts.items():
        (CONCEPTS / filename).write_text(contents, encoding="utf-8")


def write_png_exports() -> None:
    variants = {
        "primary": draw_icon(1024, "primary"),
        "monochrome": draw_icon(1024, "monochrome"),
        "dark": draw_icon(1024, "dark"),
    }
    for name, image in variants.items():
        save_png(image, BRAND / f"skyos-icon-{name}-1024.png")
        save_png(image.resize((512, 512), Image.Resampling.LANCZOS), BRAND / f"skyos-icon-{name}-512.png")

    save_png(draw_mark(1024, "primary"), SPLASH / "skyos-splash-mark-1024.png")
    save_png(draw_mark(512, "primary"), SPLASH / "skyos-splash-mark-512.png")
    save_png(draw_mark(256, "dark"), SPLASH / "skyos-splash-mark-dark-256.png")

    ios_sizes = [29, 40, 58, 60, 76, 80, 87, 120, 152, 167, 180, 1024]
    for size in ios_sizes:
        save_png(draw_icon(size, "primary"), IOS_EXPORTS / f"skyos-icon-{size}.png")

    # Xcode AppIcon catalog filenames.
    appicon_files = {
        "AppIcon20x20.png": 20,
        "AppIcon20x20@2x.png": 40,
        "AppIcon20x20@3x.png": 60,
        "AppIcon29x29.png": 29,
        "AppIcon29x29@2x.png": 58,
        "AppIcon29x29@3x.png": 87,
        "AppIcon40x40.png": 40,
        "AppIcon40x40@2x.png": 80,
        "AppIcon40x40@3x.png": 120,
        "AppIcon60x60@2x.png": 120,
        "AppIcon60x60@3x.png": 180,
        "AppIcon76x76.png": 76,
        "AppIcon76x76@2x.png": 152,
        "AppIcon83.5x83.5@2x.png": 167,
    }
    for filename, size in appicon_files.items():
        save_png(draw_icon(size, "primary", rounded=False).convert("RGB"), APP_RESOURCE_DIR / filename)
    save_png(draw_mark(1024, "primary"), APP_RESOURCE_DIR / "SKYOSBrandMark.png")

    # Export an Xcode-compatible appiconset for consumers that can use asset catalogs.
    export_appicon_files = {
        "Icon-20.png": 20,
        "Icon-20@2x.png": 40,
        "Icon-20@3x.png": 60,
        "Icon-29.png": 29,
        "Icon-29@2x.png": 58,
        "Icon-29@3x.png": 87,
        "Icon-40.png": 40,
        "Icon-40@2x.png": 80,
        "Icon-40@3x.png": 120,
        "Icon-60@2x.png": 120,
        "Icon-60@3x.png": 180,
        "Icon-76.png": 76,
        "Icon-76@2x.png": 152,
        "Icon-83.5@2x.png": 167,
        "Icon-1024.png": 1024,
    }
    for filename, size in export_appicon_files.items():
        save_png(draw_icon(size, "primary", rounded=False).convert("RGB"), IOS_APPICON / filename)

    save_png(draw_mark(1024, "primary"), IOS_BRAND / "skyos-brand-mark.png")

    mac_files = {
        "icon_16x16.png": 16,
        "icon_16x16@2x.png": 32,
        "icon_32x32.png": 32,
        "icon_32x32@2x.png": 64,
        "icon_128x128.png": 128,
        "icon_128x128@2x.png": 256,
        "icon_256x256.png": 256,
        "icon_256x256@2x.png": 512,
        "icon_512x512.png": 512,
        "icon_512x512@2x.png": 1024,
    }
    for filename, size in mac_files.items():
        save_png(draw_icon(size, "primary"), MAC_ICONSET / filename)

    for size in [16, 32, 48, 64, 180, 192, 512]:
        save_png(draw_icon(size, "primary"), FAVICONS / f"favicon-{size}.png")


def write_catalogs() -> None:
    contents = {
        "images": [
            {"idiom": "iphone", "size": "20x20", "scale": "2x", "filename": "Icon-20@2x.png"},
            {"idiom": "iphone", "size": "20x20", "scale": "3x", "filename": "Icon-20@3x.png"},
            {"idiom": "iphone", "size": "29x29", "scale": "2x", "filename": "Icon-29@2x.png"},
            {"idiom": "iphone", "size": "29x29", "scale": "3x", "filename": "Icon-29@3x.png"},
            {"idiom": "iphone", "size": "40x40", "scale": "2x", "filename": "Icon-40@2x.png"},
            {"idiom": "iphone", "size": "40x40", "scale": "3x", "filename": "Icon-40@3x.png"},
            {"idiom": "iphone", "size": "60x60", "scale": "2x", "filename": "Icon-60@2x.png"},
            {"idiom": "iphone", "size": "60x60", "scale": "3x", "filename": "Icon-60@3x.png"},
            {"idiom": "ipad", "size": "20x20", "scale": "2x", "filename": "Icon-20@2x.png"},
            {"idiom": "ipad", "size": "20x20", "scale": "1x", "filename": "Icon-20.png"},
            {"idiom": "ipad", "size": "29x29", "scale": "2x", "filename": "Icon-29@2x.png"},
            {"idiom": "ipad", "size": "29x29", "scale": "1x", "filename": "Icon-29.png"},
            {"idiom": "ipad", "size": "40x40", "scale": "2x", "filename": "Icon-40@2x.png"},
            {"idiom": "ipad", "size": "40x40", "scale": "1x", "filename": "Icon-40.png"},
            {"idiom": "ipad", "size": "76x76", "scale": "1x", "filename": "Icon-76.png"},
            {"idiom": "ipad", "size": "76x76", "scale": "2x", "filename": "Icon-76@2x.png"},
            {"idiom": "ipad", "size": "83.5x83.5", "scale": "2x", "filename": "Icon-83.5@2x.png"},
            {"idiom": "ios-marketing", "size": "1024x1024", "scale": "1x", "filename": "Icon-1024.png"},
        ],
        "info": {"author": "xcode", "version": 1},
    }
    (IOS_APPICON / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n", encoding="utf-8")
    (IOS_APPICON.parent / "Contents.json").write_text(
        json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n",
        encoding="utf-8",
    )
    (IOS_BRAND / "Contents.json").write_text(
        json.dumps(
            {
                "images": [
                    {"idiom": "universal", "filename": "skyos-brand-mark.png", "scale": "1x"}
                ],
                "info": {"author": "xcode", "version": 1},
            },
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )


def write_brand_readme() -> None:
    readme = f"""# SKYOS Branding Package

Selected concept: **Horizon S**.

Rationale:
- Professional: premium midnight/navy materials with restrained atmospheric lighting.
- Scalable: one bold stylized S remains readable from 29x29 through 1024x1024.
- Recognizable: horizon and altitude cues support the SKYOS name without cloud clipart.
- Long-term value: avoids jailbreak, terminal, hacker, toy, and retro visual language.

Palette:
- Midnight: `{PALETTE['midnight']}`
- Navy: `{PALETTE['navy']}`
- Slate: `{PALETTE['slate']}`
- Sky: `{PALETTE['sky']}`
- Silver: `{PALETTE['silver']}`
- White: `{PALETTE['white']}`

Tagline recommendation:
**SKYOS - A Smarter Mobile Workspace**

Export map:
- Primary app icon: `skyos-icon-primary-1024.png`
- Monochrome alternate: `skyos-icon-monochrome-1024.png`
- Dark mode alternate: `skyos-icon-dark-1024.png`
- SVG master: `masters/skyos-icon-master.svg`
- Splash mark: `exports/splash/skyos-splash-mark-1024.png`
- iOS exports: `exports/ios/`
- Xcode AppIcon asset set: `exports/xcode/AppIcon.appiconset/`
- macOS iconset PNGs: `exports/macos/SKYOS-iconset/`
- Favicons: `exports/favicons/`
- App bundle icon resources: `../../AppIcon*.png`
"""
    (BRAND / "README.md").write_text(readme, encoding="utf-8")


def main() -> None:
    ensure_dirs()
    legacy_brand = ROOT / "NewOSRuntime" / "NewOSResources" / "Branding"
    if legacy_brand.exists():
        shutil.rmtree(legacy_brand)
    legacy_iconset = BRAND / "exports" / "macos" / "SKYOS.iconset"
    if legacy_iconset.exists():
        shutil.rmtree(legacy_iconset)
    legacy_assets = ROOT / "NewOSRuntime" / "Assets.xcassets"
    if legacy_assets.exists():
        shutil.rmtree(legacy_assets)
    for directory in [IOS_APPICON, IOS_BRAND, MAC_ICONSET, FAVICONS, IOS_EXPORTS, SPLASH, CONCEPTS, MASTERS]:
        if directory.exists():
            for child in directory.iterdir():
                if child.is_dir():
                    shutil.rmtree(child)
                else:
                    child.unlink()
        directory.mkdir(parents=True, exist_ok=True)
    write_svg_files()
    write_png_exports()
    write_catalogs()
    write_brand_readme()
    print(f"Generated SKYOS brand assets in {BRAND}")


if __name__ == "__main__":
    main()
