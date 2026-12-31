#!/usr/bin/env python3
"""Draw the 1024x1024 OpenCode app icon for the iOS asset catalog.

The artwork is the OpenCode logo geometry taken from the upstream icon source
(ios/AppIcon.icon/Assets/logo.svg, viewBox 46 46 420 420):

    grey core   M320 224H192V352H320Z                fill #5A5858
    white frame M384 96H128V416H384Z with a hole     fill white
                M320 160H192V352H320Z

The logo is centred in an 800x800 box on a #141212 tile. The icon is opaque
(no alpha channel) because the App Store rejects icons with transparency.

Only the Python standard library is used. Usage:

    python3 scripts/make_icon.py [output.png]
"""

from __future__ import annotations

import struct
import sys
import zlib
from pathlib import Path

SIZE = 1024

TILE = (0x14, 0x12, 0x12)  # #141212
FRAME = (0xFF, 0xFF, 0xFF)  # white
CORE = (0x5A, 0x58, 0x58)  # #5A5858

# Logo placement: the 420-unit viewBox spans an 800 px square centred on the tile.
LOGO_SPAN = 800.0
VIEWBOX_ORIGIN = 46.0
VIEWBOX_SIZE = 420.0
LOGO_OFFSET = (SIZE - LOGO_SPAN) / 2.0


def to_px(unit: float) -> float:
    """Convert a coordinate in the logo's 420-unit viewBox to tile pixels."""
    return LOGO_OFFSET + (unit - VIEWBOX_ORIGIN) * LOGO_SPAN / VIEWBOX_SIZE


def rect(x0: float, y0: float, x1: float, y1: float):
    return (to_px(x0), to_px(y0), to_px(x1), to_px(y1))


# Painted back to front. The hole shows the tile colour again.
FRAME_RECT = rect(128, 96, 384, 416)
HOLE_RECT = rect(192, 160, 320, 352)
CORE_RECT = rect(192, 224, 320, 352)


def coverage(lo: float, hi: float, pixels: int):
    """Exact per-pixel coverage (0..1) of a span along one axis."""
    out = []
    for i in range(pixels):
        a = max(float(i), lo)
        b = min(float(i + 1), hi)
        out.append(b - a if b > a else 0.0)
    return out


def blend(dst, src, alpha: float):
    if alpha <= 0.0:
        return dst
    if alpha >= 1.0:
        return src
    return tuple(d + (s - d) * alpha for d, s in zip(dst, src))


def render() -> list[bytes]:
    layers = (
        (FRAME_RECT, FRAME),
        (HOLE_RECT, TILE),
        (CORE_RECT, CORE),
    )
    spans = []
    for (x0, y0, x1, y1), colour in layers:
        spans.append((coverage(x0, x1, SIZE), coverage(y0, y1, SIZE), colour))

    row_bg = bytes(TILE)
    rows = []
    for y in range(SIZE):
        active = [(cx, cy[y], colour) for cx, cy, colour in spans if cy[y] > 0.0]
        if not active:
            rows.append(b"\x00" + row_bg * SIZE)
            continue
        line = bytearray()
        for x in range(SIZE):
            px = TILE
            for cx, ca, colour in active:
                a = cx[x] * ca
                if a > 0.0:
                    px = blend(px, colour, a)
            line += bytes((round(px[0]), round(px[1]), round(px[2])))
        rows.append(b"\x00" + bytes(line))
    return rows


def chunk(tag: bytes, data: bytes) -> bytes:
    return (
        struct.pack(">I", len(data))
        + tag
        + data
        + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    )


def encode_png(rows: list[bytes]) -> bytes:
    header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0)  # 8-bit RGB, opaque
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", header)
        + chunk(b"IDAT", zlib.compress(b"".join(rows), 9))
        + chunk(b"IEND", b"")
    )


def main() -> int:
    root = Path(__file__).resolve().parent.parent
    default_out = root / "OpenCode" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon1024.png"
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else default_out
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(encode_png(render()))
    print(f"Wrote {out} ({out.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
