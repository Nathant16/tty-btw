#!/usr/bin/env python3
import gzip
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FONT = ROOT / "assets" / "fonts" / "tty-btw-16.psf.gz"

data = gzip.decompress(FONT.read_bytes())
magic, version, header_size, flags, length, charsize, height, width = struct.unpack_from(
    "<IIIIIIII", data, 0
)
assert magic.to_bytes(4, "little") == bytes((0x72, 0xB5, 0x4A, 0x86)), "not PSF2"
assert (width, height) == (16, 32), (width, height)
assert charsize == 64, charsize
assert length == 256, f"kernel VT needs exactly 256 glyphs, got {length}"
assert flags & 1, "missing unicode table"

pos = header_size + length * charsize
entries = []
cur = []
for byte in data[pos:]:
    if byte == 0xFF:
        entries.append(bytes(cur))
        cur = []
    else:
        cur.append(byte)

codepoints = set()
for entry in entries:
    if not entry:
        continue
    for char in entry.decode("utf-8"):
        codepoints.add(ord(char))

for cp in (0x256D, 0x2500, 0x2570, 0x25B8, 0xF303, 0x03BB, 0x041F, 0x044F):
    assert cp in codepoints, f"missing U+{cp:04X}"

print(f"console font: ok ({len(codepoints)} mapped codepoints)")
