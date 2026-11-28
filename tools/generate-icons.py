#!/usr/bin/env python3
"""Generate app and tray ICO files for 场景热键."""
from __future__ import annotations

from io import BytesIO
from pathlib import Path
import struct

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets"
ASSETS.mkdir(exist_ok=True)

FONT_BOLD = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"

# (bg, fg, border)
THEMES = {
    "app":   ((37, 99, 235), (255, 255, 255), (29, 78, 216)),
    "on":    ((22, 163, 74), (255, 255, 255), (21, 128, 61)),
    "off":   ((107, 114, 128), (255, 255, 255), (75, 85, 99)),
    "en":    ((37, 99, 235), (255, 255, 255), (30, 64, 175)),
    "zh":    ((220, 38, 38), (255, 255, 255), (153, 27, 27)),
    "ovr":   ((5, 150, 105), (255, 255, 255), (4, 120, 87)),
}

# Prefer Latin at 16px when the CJK glyph would be muddy.
LABELS = {
    "app": {16: "键", 20: "键", 24: "键", 32: "键", 48: "键", 256: "键"},
    "on":  {16: "开", 20: "开", 24: "开", 32: "开", 48: "开", 256: "开"},
    "off": {16: "关", 20: "关", 24: "关", 32: "关", 48: "关", 256: "关"},
    "en":  {16: "EN", 20: "EN", 24: "EN", 32: "EN", 48: "英", 256: "英"},
    "zh":  {16: "中", 20: "中", 24: "中", 32: "中", 48: "中", 256: "中"},
    "ovr": {16: "临", 20: "临", 24: "临", 32: "临", 48: "临", 256: "临"},
}


def font_for(size: int, text: str) -> ImageFont.FreeTypeFont:
    if len(text) == 1:
        px = int(size * 0.70) if size >= 24 else int(size * 0.78)
    else:
        px = int(size * 0.48) if size >= 24 else 9
    if size <= 16 and text == "EN":
        px = 9
    if size <= 16 and len(text) == 1:
        px = 12
    if size == 20 and text == "EN":
        px = 11
    last_err = None
    for idx in (2, 0, 3, 1, 4):  # prefer SC
        try:
            return ImageFont.truetype(FONT_BOLD, px, index=idx)
        except Exception as e:
            last_err = e
    raise RuntimeError(last_err)


def closest_label(kind: str, size: int) -> str:
    table = LABELS[kind]
    if size in table:
        return table[size]
    keys = sorted(table)
    return table[min(keys, key=lambda k: abs(k - size))]


def render_size(kind: str, size: int) -> Image.Image:
    bg, fg, border = THEMES[kind]
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    pad = 0 if size <= 16 else max(1, size // 32)
    radius = max(2, size // 5)
    box = (pad, pad, size - 1 - pad, size - 1 - pad)
    width = max(1, size // 32) if size >= 32 else 1
    draw.rounded_rectangle(box, radius=radius, fill=bg, outline=border, width=width)

    text = closest_label(kind, size)
    f = font_for(size, text)
    bbox = draw.textbbox((0, 0), text, font=f)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    x = (size - tw) / 2 - bbox[0]
    y = (size - th) / 2 - bbox[1] - (size * 0.04 if size >= 32 else (0.6 if size >= 20 else 0.4))
    if kind == "app" and size >= 128:
        y -= size * 0.04
    if size >= 48:
        draw.text((x, y + size * 0.02), text, font=f, fill=(0, 0, 0, 60))
    draw.text((x, y), text, font=f, fill=fg)

    if kind == "ovr" and size >= 24:
        r = max(2, size // 16)
        cx, cy = size - pad - r - 2, pad + r + 2
        draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(254, 240, 138))

    if kind == "app" and size >= 128:
        kw = size // 10
        gap = size // 28
        total = 3 * kw + 2 * gap
        start = (size - total) // 2
        ky = int(size * 0.78)
        for i in range(3):
            kx = start + i * (kw + gap)
            draw.rounded_rectangle(
                (kx, ky, kx + kw, ky + kw * 0.7),
                radius=kw // 5,
                outline=fg,
                width=max(2, size // 128),
            )
    return img


def to_png_bytes(im: Image.Image) -> bytes:
    buf = BytesIO()
    im.save(buf, format="PNG")
    return buf.getvalue()


def write_ico(path: Path, images: list[Image.Image]) -> None:
    """Multi-size ICO with embedded PNG images (Vista+ / Windows 10/11)."""
    count = len(images)
    entries = []
    blobs = []
    offset = 6 + 16 * count
    for im in images:
        blob = to_png_bytes(im)
        w, h = im.size
        entries.append((w, h, len(blob), offset))
        blobs.append(blob)
        offset += len(blob)
    out = BytesIO()
    out.write(struct.pack("<HHH", 0, 1, count))
    for w, h, nbytes, off in entries:
        out.write(struct.pack(
            "<BBBBHHII",
            0 if w >= 256 else w,
            0 if h >= 256 else h,
            0, 0, 1, 32, nbytes, off,
        ))
    for blob in blobs:
        out.write(blob)
    path.write_bytes(out.getvalue())


def main() -> None:
    tray_sizes = [16, 20, 24, 32, 48]
    app_sizes = [16, 20, 24, 32, 48, 256]
    mapping = {
        "app": ("icon.ico", app_sizes),
        "on":  ("tray-on.ico", tray_sizes),
        "off": ("tray-off.ico", tray_sizes),
        "en":  ("tray-en.ico", tray_sizes),
        "zh":  ("tray-zh.ico", tray_sizes),
        "ovr": ("tray-override.ico", tray_sizes),
    }
    # Remove leftover paused assets from the earlier IME-only draft.
    for leftover in ASSETS.glob("tray-paused*"):
        leftover.unlink()

    for kind, (name, sizes) in mapping.items():
        images = [render_size(kind, s) for s in sizes]
        dest = ASSETS / name
        write_ico(dest, images)
        images[0].resize((64, 64), Image.Resampling.NEAREST).save(
            ASSETS / f"{Path(name).stem}-16.png"
        )
        img32 = next(im for im in images if im.size[0] == 32)
        img32.resize((96, 96), Image.Resampling.NEAREST).save(
            ASSETS / f"{Path(name).stem}-32.png"
        )
        images[-1].resize((128, 128), Image.Resampling.LANCZOS).save(
            ASSETS / f"{Path(name).stem}.png"
        )
        print(name, "bytes", dest.stat().st_size, "sizes", sizes)


if __name__ == "__main__":
    main()
