#!/usr/bin/env python3
"""Build the tty-btw console font.

Combines Terminus (ASCII, box drawing, blocks) with JetBrainsMono Nerd Font
(Cyrillic, Greek, the Arch icon and a few symbols). The result is a PSF2 font
for the Linux kernel console.

Requires: python-pillow, a Terminus PSF and JetBrainsMono Nerd Font.
"""

from __future__ import annotations

import argparse
import gzip
import struct
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

PSF2_MAGIC = bytes((0x72, 0xB5, 0x4A, 0x86))
CELL_W = 16
CELL_H = 32
GLYPH_BYTES = CELL_H * ((CELL_W + 7) // 8)

# The kernel VT accepts at most 256 glyphs, so select only what the rice
# needs: ASCII, Cyrillic, the prompt symbols and a few common extras.
BOX_CODEPOINTS = (0x2500, 0x2502, 0x250C, 0x2510, 0x2514, 0x2518,
                  0x256D, 0x256E, 0x256F, 0x2570)
SELECTED_CODEPOINTS = (
    list(range(0x0020, 0x007F))       # ASCII
    + list(range(0x0400, 0x0460))     # Cyrillic
    + [0x03B1, 0x03B2, 0x03B3, 0x03BB, 0x03C0, 0x03C3, 0x03A3, 0x03A9]
    + [0x00B0, 0x00B7, 0x2013, 0x2014, 0x2026, 0x2022]  # common punctuation
    + [0x2190, 0x2191, 0x2192, 0x2193]                    # arrows
    + [0x2713, 0x2717]                                    # check/cross
    + [0x25B8]                                            # ▸
    + list(BOX_CODEPOINTS)
    + [0xF303]                                            # Nerd Font Arch icon
)


def parse_psf2(path: Path):
    data = gzip.decompress(path.read_bytes()) if path.suffix == ".gz" else path.read_bytes()
    magic, version, header_size, flags, length, charsize, height, width = struct.unpack_from(
        "<IIIIIIII", data, 0
    )
    if magic.to_bytes(4, "little") != PSF2_MAGIC:
        raise SystemExit(f"{path}: not a PSF2 font")
    if (width, height) != (CELL_W, CELL_H) or charsize != GLYPH_BYTES:
        raise SystemExit(f"{path}: unsupported cell {width}x{height}, charsize {charsize}")

    glyphs = [data[header_size + i * charsize : header_size + (i + 1) * charsize] for i in range(length)]
    mapping: list[list[int]] = [[] for _ in glyphs]

    if flags & 1:
        pos = header_size + length * charsize
        entry: list[int] = []
        slot = 0
        raw = data[pos:]
        idx = 0
        while idx < len(raw):
            byte = raw[idx]
            if byte == 0xFF:
                if slot < len(mapping):
                    mapping[slot] = entry
                slot += 1
                entry = []
            elif byte == 0xFE:
                pass
            else:
                start = idx
                while idx < len(raw) and raw[idx] not in (0xFF, 0xFE):
                    idx += 1
                try:
                    text = raw[start:idx].decode("utf-8")
                    entry.extend(ord(ch) for ch in text)
                except UnicodeDecodeError:
                    pass
                continue
            idx += 1
        if entry and slot < len(mapping):
            mapping[slot] = entry

    return version, glyphs, mapping


def render_glyph(char: str, font_path: Path, scale_to_fit: bool = False) -> bytes:
    image = Image.new("L", (CELL_W, CELL_H), 0)
    draw = ImageDraw.Draw(image)
    font = ImageFont.truetype(str(font_path), 26)

    if scale_to_fit:
        # Render large, crop to the ink box, then fit into the cell.
        canvas = Image.new("L", (96, 96), 0)
        ImageDraw.Draw(canvas).text(
            (48, 48), char, font=ImageFont.truetype(str(font_path), 64), fill=255, anchor="mm"
        )
        bbox = canvas.getbbox()
        if bbox:
            glyph = canvas.crop(bbox)
            ratio = min((CELL_W - 2) / glyph.width, (CELL_H - 2) / glyph.height)
            size = (max(1, int(glyph.width * ratio)), max(1, int(glyph.height * ratio)))
            glyph = glyph.resize(size, Image.Resampling.LANCZOS)
            image.paste(glyph, ((CELL_W - size[0]) // 2, (CELL_H - size[1]) // 2))
    else:
        draw.text((CELL_W / 2, CELL_H / 2), char, font=font, fill=255, anchor="mm")

    out = bytearray()
    for y in range(CELL_H):
        row = 0
        for x in range(CELL_W):
            if image.getpixel((x, y)) >= 128:
                row |= 1 << (CELL_W - 1 - x)
        out.extend(row.to_bytes((CELL_W + 7) // 8, "big"))
    return bytes(out)


def box_glyph(codepoint: int) -> bytes:
    """Draw clean box-drawing glyphs for the 16x32 cell."""
    image = Image.new("L", (CELL_W, CELL_H), 0)
    draw = ImageDraw.Draw(image)
    t = 2  # line thickness

    def hline(y: int, x0: int = 0, x1: int = CELL_W - 1) -> None:
        draw.rectangle((x0, y, x1, y + t - 1), fill=255)

    def vline(x: int, y0: int = 0, y1: int = CELL_H - 1) -> None:
        draw.rectangle((x, y0, x + t - 1, y1), fill=255)

    if codepoint == 0x2500:  # ─
        hline(CELL_H // 2 - 1)
    elif codepoint == 0x2502:  # │
        vline(CELL_W // 2 - 1)
    elif codepoint == 0x250C:  # ┌
        hline(0, CELL_W // 2, CELL_W - 1)
        vline(0, CELL_H // 2, CELL_H - 1)
    elif codepoint == 0x2510:  # ┐
        hline(0, 0, CELL_W // 2 - 1)
        vline(CELL_W - t, CELL_H // 2, CELL_H - 1)
    elif codepoint == 0x2514:  # └
        hline(CELL_H - t, CELL_W // 2, CELL_W - 1)
        vline(0, 0, CELL_H // 2)
    elif codepoint == 0x2518:  # ┘
        hline(CELL_H - t, 0, CELL_W // 2 - 1)
        vline(CELL_W - t, 0, CELL_H // 2)
    elif codepoint == 0x256D:  # ╭
        draw.arc((0, 0, CELL_W - 1, CELL_H // 2 - 1), 180, 270, fill=255, width=t)
        hline(0, CELL_W // 2, CELL_W - 1)
        vline(0, CELL_H // 4, CELL_H - 1)
    elif codepoint == 0x256E:  # ╮
        draw.arc((0, 0, CELL_W - 1, CELL_H // 2 - 1), 270, 360, fill=255, width=t)
        hline(0, 0, CELL_W // 2 - 1)
        vline(CELL_W - t, CELL_H // 4, CELL_H - 1)
    elif codepoint == 0x256F:  # ╯
        draw.arc((0, CELL_H // 2, CELL_W - 1, CELL_H - 1), 0, 90, fill=255, width=t)
        hline(CELL_H - t, 0, CELL_W // 2 - 1)
        vline(CELL_W - t, 0, CELL_H * 3 // 4)
    elif codepoint == 0x2570:  # ╰
        draw.arc((0, CELL_H // 2, CELL_W - 1, CELL_H - 1), 90, 180, fill=255, width=t)
        hline(CELL_H - t, CELL_W // 2, CELL_W - 1)
        vline(0, 0, CELL_H * 3 // 4)

    out = bytearray()
    for y in range(CELL_H):
        row = 0
        for x in range(CELL_W):
            if image.getpixel((x, y)) >= 128:
                row |= 1 << (CELL_W - 1 - x)
        out.extend(row.to_bytes((CELL_W + 7) // 8, "big"))
    return bytes(out)


def build(terminus: Path, nerd_font: Path, output: Path) -> None:
    _, terminus_glyphs, terminus_mapping = parse_psf2(terminus)
    terminus_by_cp: dict[int, bytes] = {}
    for slot, cps in enumerate(terminus_mapping):
        for cp in cps:
            terminus_by_cp.setdefault(cp, terminus_glyphs[slot])

    blank = bytes(GLYPH_BYTES)
    # The kernel console font reserves glyph 32 for the blank/space glyph.
    glyphs: list[bytes] = [blank] * 32
    mapping: list[list[int]] = [[] for _ in range(32)]
    glyphs.append(blank)
    mapping.append([0x0020])

    for cp in SELECTED_CODEPOINTS:
        if cp == 0x0020:
            continue
        if cp in BOX_CODEPOINTS:
            glyph = box_glyph(cp)
        elif cp in terminus_by_cp:
            glyph = terminus_by_cp[cp]
        else:
            glyph = render_glyph(
                chr(cp), nerd_font, scale_to_fit=(cp >= 0xE000 or cp == 0x03BB)
            )
        glyphs.append(glyph)
        mapping.append([cp])

    if len(glyphs) > 256:
        raise SystemExit(f"too many glyphs: {len(glyphs)} (kernel VT limit is 256)")
    while len(glyphs) < 256:
        glyphs.append(blank)
        mapping.append([])

    unicode_table = bytearray()
    for cps in mapping:
        for cp in cps:
            unicode_table.extend(chr(cp).encode("utf-8"))
        unicode_table.append(0xFF)

    header = struct.pack(
        "<IIIIIIII",
        int.from_bytes(PSF2_MAGIC, "little"),
        0,
        32,
        1,
        len(glyphs),
        GLYPH_BYTES,
        CELL_H,
        CELL_W,
    )
    raw = header + b"".join(glyphs) + bytes(unicode_table)
    output.parent.mkdir(parents=True, exist_ok=True)
    with gzip.open(output, "wb", compresslevel=9) as fh:
        fh.write(raw)
    print(f"{output}: {len(glyphs)} glyphs, {len(raw)} bytes")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--terminus", type=Path, required=True)
    parser.add_argument(
        "--nerd-font",
        type=Path,
        default=Path("/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Regular.ttf"),
    )
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    build(args.terminus, args.nerd_font, args.output)


if __name__ == "__main__":
    main()
