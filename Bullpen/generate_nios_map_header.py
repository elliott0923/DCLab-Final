#!/usr/bin/env python3
"""Generate the Nios fixed-map header from a 10x10 area-map JSON file."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Iterable, List


GRID_SIZE = 10
DEFAULT_OUT = Path(
    "DE2_115_NIOS_HOST_MOUSE_VGA/software/DE2_115_NIOS_HOST_MOUSE_VGA/"
    "bullpen_generated_map.h"
)


def _c_chunks(text: str, width: int = 50) -> str:
    return " \\\n".join(f'    "{text[i:i + width]}"' for i in range(0, len(text), width))


def _flatten(rows: Iterable[Iterable[int]]) -> List[int]:
    return [int(cell) for row in rows for cell in row]


def load_area_json(path: Path) -> List[int]:
    data = json.loads(path.read_text())
    if len(data) != GRID_SIZE or any(len(row) != GRID_SIZE for row in data):
        raise ValueError("area map JSON must be a 10x10 array")

    cells = _flatten(data)
    if len(cells) != GRID_SIZE * GRID_SIZE:
        raise ValueError("area map must contain exactly 100 cells")
    if any(cell < 0 or cell > 15 for cell in cells):
        raise ValueError("area IDs must be 0..15")
    return cells


def write_header(path: Path, area: List[int], players: str) -> None:
    if len(players) != GRID_SIZE * GRID_SIZE or any(ch not in "01" for ch in players):
        raise ValueError("players must be exactly 100 bits")

    area_nibbles = "".join(f"{cell:x}" for cell in area)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(
        "#ifndef BULLPEN_GENERATED_MAP_H\n"
        "#define BULLPEN_GENERATED_MAP_H\n\n"
        "#define BULLPEN_GENERATED_PLAYERS \\\n"
        f"{_c_chunks(players)}\n\n"
        "#define BULLPEN_GENERATED_AREA \\\n"
        f"{_c_chunks(area_nibbles)}\n\n"
        "#endif\n"
    )
    print(f"[nios-map] wrote {path}")
    print(f"[nios-map] area: {area_nibbles}")
    print(f"[nios-map] players: {players}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Nios fixed-map header from OpenCV JSON.")
    parser.add_argument("--map-json", required=True, type=Path, help="10x10 area map JSON from opencv_fpga_capture.py")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT, help="Generated header path")
    parser.add_argument("--players", default="0" * 100, help="Optional 100-bit player/cow map")
    args = parser.parse_args()

    area = load_area_json(args.map_json)
    write_header(args.out, area, args.players)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
