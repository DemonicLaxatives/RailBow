"""Draws the text maps tests/methods.sh collects (methods-<layout>-<mode>.txt) as
one PNG: layouts down, modes across, each tile a small square in about the
colour of the tile the scenario lays for that offset. Standard library only.

Usage: python3 tests/draw_maps.py <folder with the maps> <out.png>
"""
import pathlib
import struct
import sys
import zlib

CELL = 6  # pixels per tile
GAP = 12  # pixels between maps
# the offsets' tiles (tests/railbow-test/scenarios/methods): right 1-9, left a-i
COLOURS = {
    "1": (190, 50, 40), "2": (225, 120, 30), "3": (230, 200, 40), "5": (60, 160, 60),
    "6": (40, 170, 180), "8": (40, 80, 200),
    "a": (230, 120, 190), "b": (130, 60, 170), "c": (40, 40, 40), "e": (120, 80, 40),
    "f": (160, 220, 40), "h": (250, 170, 0),
    "#": (110, 110, 120), ".": (200, 190, 160),
}
MODES = ["nearest", "left", "right"]


def png(path, width, height, pixels):
    """pixels: rows of (r, g, b)"""
    raw = b"".join(b"\0" + bytes(c for px in row for c in px) for row in pixels)

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)))
        f.write(chunk(b"IDAT", zlib.compress(raw, 9)))
        f.write(chunk(b"IEND", b""))


def main(folder, out):
    folder = pathlib.Path(folder)
    maps = {}
    for p in sorted(folder.glob("methods-*.txt")):
        layout, mode = p.stem[len("methods-"):].rsplit("-", 1)
        maps[(layout, mode)] = p.read_text().splitlines()
    layouts = sorted({k[0] for k in maps}, key=lambda l: (l.split("-")[0], l))
    modes = [m for m in MODES if any(k[1] == m for k in maps)]
    rows, cols = len(maps[next(iter(maps))]), len(maps[next(iter(maps))][0])
    mw, mh = cols * CELL, rows * CELL
    width, height = len(modes) * (mw + GAP), len(layouts) * (mh + GAP)
    pixels = [[(255, 255, 255)] * width for _ in range(height)]
    for i, layout in enumerate(layouts):
        for j, mode in enumerate(modes):
            lines = maps.get((layout, mode), [])
            for y, line in enumerate(lines):
                for x, ch in enumerate(line):
                    colour = COLOURS.get(ch, (255, 0, 255))
                    for dy in range(CELL):
                        row = pixels[i * (mh + GAP) + y * CELL + dy]
                        for dx in range(CELL):
                            row[j * (mw + GAP) + x * CELL + dx] = colour
    png(out, width, height, pixels)
    print("rows:", ", ".join(layouts), "| columns:", ", ".join(modes))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
