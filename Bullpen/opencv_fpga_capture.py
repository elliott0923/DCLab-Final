#!/usr/bin/env python3
"""
Capture an iPad/HDMI capture-card feed, detect a 10x10 Bullpen board, and print
the packed FPGA inputs used by the RTL:

    player_board[99:0]       bit i = cow exists at row-major cell i
    area_map[399:0]          nibble i = area id at row-major cell i

Controls:
    left click     During calibration: choose board corners TL, TR, BR, BL.
                   After calibration: toggle a cell override in the warped view.
    p              Print the current FPGA data immediately.
    m              Print the current color number map only, including Verilog area_map.
    a              Toggle fixed area map / color-clustered area map.
    x              Clear manual cow overrides.
    r              Reset board-corner calibration.
    q or Esc       Quit.

Install:
    python3 -m pip install opencv-python numpy pillow

Example:
    python3 Bullpen/opencv_fpga_capture.py --camera 0
    python3 Bullpen/opencv_fpga_capture.py --image IMG_2896.jpg --auto-corners --color-area-map --once
    python3 Bullpen/opencv_fpga_capture.py --image IMG_2896.jpg --auto-corners --map-only --save-map Bullpen/area_map_IMG_2896.json
    python3 Bullpen/opencv_fpga_capture.py --screen --select-region --auto-corners --color-area-map
"""

from __future__ import annotations

import argparse
import json
import os
import shlex
import subprocess
import sys
import time
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import cv2
import numpy as np


GRID_SIZE = 10
WARP_SIZE = 800
CELL_SIZE = WARP_SIZE // GRID_SIZE
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".bmp", ".webp", ".tif", ".tiff"}

# Same map currently used by the Verilog testbench and Python solvers.
DEFAULT_AREA_MAP_2D = [
    [0, 0, 8, 8, 8, 9, 9, 9, 9, 9],
    [0, 0, 0, 8, 8, 8, 9, 9, 9, 9],
    [0, 0, 0, 8, 8, 8, 8, 9, 6, 6],
    [0, 1, 2, 3, 8, 8, 6, 6, 6, 6],
    [1, 1, 2, 3, 3, 3, 3, 3, 6, 7],
    [1, 2, 2, 2, 2, 2, 6, 6, 6, 7],
    [1, 4, 4, 2, 5, 5, 5, 6, 6, 7],
    [4, 4, 4, 4, 5, 5, 5, 6, 6, 6],
    [4, 4, 4, 4, 5, 5, 5, 6, 6, 6],
    [4, 4, 4, 4, 5, 5, 5, 5, 6, 6],
]


Point = Tuple[int, int]
Rect = Tuple[int, int, int, int]


class AppState:
    def __init__(self, calibration_file: Path):
        self.calibration_file = calibration_file
        self.corners: List[Point] = []
        self.manual_overrides: Dict[int, int] = {}
        self.mouse_window = ""
        self.use_color_area_map = False
        self.latest_cows = [0] * (GRID_SIZE * GRID_SIZE)

    @property
    def calibrated(self) -> bool:
        return len(self.corners) == 4


def flatten_area_map(area_map_2d: List[List[int]]) -> List[int]:
    return [cell for row in area_map_2d for cell in row]


def load_area_map(path: Optional[Path]) -> List[int]:
    if path is None:
        return flatten_area_map(DEFAULT_AREA_MAP_2D)

    data = json.loads(path.read_text())
    if len(data) != GRID_SIZE or any(len(row) != GRID_SIZE for row in data):
        raise ValueError("area map JSON must be a 10x10 array")

    area_map = [int(cell) for row in data for cell in row]
    if any(cell < 0 or cell > 15 for cell in area_map):
        raise ValueError("area ids must fit in 4 bits: 0..15")
    return area_map


def save_calibration(state: AppState) -> None:
    state.calibration_file.write_text(json.dumps({"corners": state.corners}, indent=2))
    print(f"Saved calibration: {state.calibration_file}")


def load_calibration(state: AppState) -> None:
    if not state.calibration_file.exists():
        return
    data = json.loads(state.calibration_file.read_text())
    corners = data.get("corners", [])
    if len(corners) == 4:
        state.corners = [(int(x), int(y)) for x, y in corners]
        print(f"Loaded calibration: {state.calibration_file}")


def perspective_warp(frame: np.ndarray, corners: List[Point]) -> np.ndarray:
    src = np.float32(corners)
    dst = np.float32(
        [
            [0, 0],
            [WARP_SIZE - 1, 0],
            [WARP_SIZE - 1, WARP_SIZE - 1],
            [0, WARP_SIZE - 1],
        ]
    )
    matrix = cv2.getPerspectiveTransform(src, dst)
    return cv2.warpPerspective(frame, matrix, (WARP_SIZE, WARP_SIZE))


def order_corners(points: np.ndarray) -> List[Point]:
    points = np.float32(points).reshape(4, 2)
    sums = points.sum(axis=1)
    diffs = np.diff(points, axis=1).reshape(4)
    ordered = np.zeros((4, 2), dtype=np.float32)
    ordered[0] = points[np.argmin(sums)]   # top-left
    ordered[2] = points[np.argmax(sums)]   # bottom-right
    ordered[1] = points[np.argmin(diffs)]  # top-right
    ordered[3] = points[np.argmax(diffs)]  # bottom-left
    return [(int(x), int(y)) for x, y in ordered]


def auto_detect_board_corners(frame: np.ndarray) -> Optional[List[Point]]:
    hsv = cv2.cvtColor(frame, cv2.COLOR_BGR2HSV)
    saturation = hsv[:, :, 1]
    value = hsv[:, :, 2]

    # The board/grid outline is dark and saturated in the current screenshots.
    mask = cv2.inRange(value, 0, 145) & cv2.inRange(saturation, 35, 255)
    kernel = np.ones((9, 9), np.uint8)
    mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, kernel, iterations=2)
    mask = cv2.dilate(mask, kernel, iterations=1)

    contours, _ = cv2.findContours(mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    if not contours:
        return None

    image_area = frame.shape[0] * frame.shape[1]
    candidates = sorted(contours, key=cv2.contourArea, reverse=True)
    for contour in candidates[:8]:
        area = cv2.contourArea(contour)
        if area < image_area * 0.15:
            continue

        perimeter = cv2.arcLength(contour, True)
        approx = cv2.approxPolyDP(contour, 0.02 * perimeter, True)
        if len(approx) == 4:
            return order_corners(approx)

        rect = cv2.minAreaRect(contour)
        box = cv2.boxPoints(rect)
        return order_corners(box)

    return None


def auto_detect_board_rect(frame: np.ndarray) -> Optional[Rect]:
    hsv = cv2.cvtColor(frame, cv2.COLOR_BGR2HSV)
    saturation = hsv[:, :, 1]
    value = hsv[:, :, 2]

    # The board cells are much more saturated than the pink app background.
    # Detect the colored connected component, then split its bounding box as 10x10.
    mask = np.zeros(frame.shape[:2], dtype=np.uint8)
    mask[(saturation > 40) & (value > 80)] = 255

    height, width = mask.shape
    # Ignore black side margins and top/bottom UI where possible without baking in
    # one exact iPad resolution.
    mask[: int(height * 0.18), :] = 0
    mask[int(height * 0.85) :, :] = 0
    mask[:, : int(width * 0.22)] = 0
    mask[:, int(width * 0.78) :] = 0

    kernel = np.ones((5, 5), np.uint8)
    mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, kernel, iterations=2)
    mask = cv2.morphologyEx(mask, cv2.MORPH_OPEN, kernel, iterations=1)

    contours, _ = cv2.findContours(mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    if not contours:
        return None

    image_area = frame.shape[0] * frame.shape[1]
    candidates = []
    for contour in contours:
        area = cv2.contourArea(contour)
        if area < image_area * 0.02:
            continue
        x, y, rect_width, rect_height = cv2.boundingRect(contour)
        if rect_width < 80 or rect_height < 80:
            continue
        aspect = rect_height / float(rect_width)
        if aspect < 0.7 or aspect > 1.8:
            continue
        candidates.append((area, x, y, rect_width, rect_height))

    if not candidates:
        return None

    _, x, y, rect_width, rect_height = max(candidates, key=lambda item: item[0])
    return x, y, rect_width, rect_height


def cell_roi(warped: np.ndarray, row: int, col: int, margin: float = 0.18) -> np.ndarray:
    pad = int(CELL_SIZE * margin)
    y0 = row * CELL_SIZE + pad
    y1 = (row + 1) * CELL_SIZE - pad
    x0 = col * CELL_SIZE + pad
    x1 = (col + 1) * CELL_SIZE - pad
    return warped[y0:y1, x0:x1]


def detect_cows(
    warped: np.ndarray,
    dark_value_threshold: int,
    dark_ratio_threshold: float,
    min_contour_area: int,
) -> List[int]:
    cows = [0] * (GRID_SIZE * GRID_SIZE)

    for row in range(GRID_SIZE):
        for col in range(GRID_SIZE):
            roi = cell_roi(warped, row, col)
            hsv = cv2.cvtColor(roi, cv2.COLOR_BGR2HSV)
            value = hsv[:, :, 2]
            saturation = hsv[:, :, 1]

            # Cows/icons are usually dark or strongly saturated compared with
            # the flat region color. The contour check rejects text/grid noise.
            dark_mask = cv2.inRange(value, 0, dark_value_threshold)
            saturated_dark_mask = cv2.inRange(saturation, 70, 255) & dark_mask
            mask = cv2.medianBlur(dark_mask | saturated_dark_mask, 5)

            dark_ratio = float(cv2.countNonZero(mask)) / float(mask.size)
            contours, _ = cv2.findContours(mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
            largest_area = max((cv2.contourArea(c) for c in contours), default=0.0)

            idx = row * GRID_SIZE + col
            if dark_ratio >= dark_ratio_threshold and largest_area >= min_contour_area:
                cows[idx] = 1

    return cows


def apply_manual_overrides(cows: List[int], overrides: Dict[int, int]) -> List[int]:
    result = cows[:]
    for idx, value in overrides.items():
        result[idx] = value
    return result


def connected_area_map_from_samples(samples: np.ndarray, merge_threshold: float) -> Optional[List[int]]:
    parent = list(range(GRID_SIZE * GRID_SIZE))

    def find(idx: int) -> int:
        while parent[idx] != idx:
            parent[idx] = parent[parent[idx]]
            idx = parent[idx]
        return idx

    def union(left: int, right: int) -> None:
        root_left = find(left)
        root_right = find(right)
        if root_left != root_right:
            parent[root_right] = root_left

    for row in range(GRID_SIZE):
        for col in range(GRID_SIZE):
            idx = row * GRID_SIZE + col
            if col + 1 < GRID_SIZE:
                right = idx + 1
                if np.linalg.norm(samples[idx] - samples[right]) <= merge_threshold:
                    union(idx, right)
            if row + 1 < GRID_SIZE:
                down = idx + GRID_SIZE
                if np.linalg.norm(samples[idx] - samples[down]) <= merge_threshold:
                    union(idx, down)

    remap: Dict[int, int] = {}
    area_map: List[int] = []
    for idx in range(GRID_SIZE * GRID_SIZE):
        root = find(idx)
        if root not in remap:
            remap[root] = len(remap)
        area_map.append(remap[root])

    # The hardware-side solver currently expects the 10 region ids 0..9.
    if len(remap) != GRID_SIZE:
        return None
    return area_map


def kmeans_area_map_from_samples(samples: np.ndarray) -> List[int]:
    sample_array = np.float32(samples)
    criteria = (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 80, 0.2)
    cv2.setRNGSeed(12345)
    _, labels, centers = cv2.kmeans(
        sample_array,
        GRID_SIZE,
        None,
        criteria,
        30,
        cv2.KMEANS_PP_CENTERS,
    )

    # Renumber clusters by top-to-bottom, left-to-right first appearance. FPGA
    # only needs equal-region cells to share the same id.
    remap: Dict[int, int] = {}
    area_map: List[int] = []
    for label in labels.flatten().tolist():
        label = int(label)
        if label not in remap:
            remap[label] = len(remap)
        area_map.append(remap[label])

    if len(centers) > 15:
        raise ValueError("detected too many area ids for a 4-bit area_map")
    return area_map


def sample_cell_color(roi: np.ndarray) -> np.ndarray:
    hsv = cv2.cvtColor(roi, cv2.COLOR_BGR2HSV)
    lab = cv2.cvtColor(roi, cv2.COLOR_BGR2LAB)

    # Use only bright interior pixels so dark grid lines, shadows, and
    # small icon/text artifacts do not dominate the cell color sample.
    value = hsv[:, :, 2]
    mask = value > 80
    pixels = lab[mask]
    if len(pixels) < 32:
        pixels = lab.reshape(-1, 3)

    return np.median(pixels, axis=0)


def detect_area_map_from_samples(samples: np.ndarray, merge_threshold: float) -> List[int]:
    connected_area_map = connected_area_map_from_samples(samples, merge_threshold)
    if connected_area_map is not None:
        return connected_area_map

    print(
        f"Connected color merge did not produce {GRID_SIZE} regions; "
        "falling back to k-means."
    )
    return kmeans_area_map_from_samples(samples)


def detect_area_map_by_color(warped: np.ndarray, merge_threshold: float) -> List[int]:
    samples = []
    for row in range(GRID_SIZE):
        for col in range(GRID_SIZE):
            roi = cell_roi(warped, row, col, margin=0.33)
            samples.append(sample_cell_color(roi))

    sample_array = np.float32(samples)
    return detect_area_map_from_samples(sample_array, merge_threshold)


def detect_area_map_by_fixed_grid(frame: np.ndarray, grid_rect: Rect, merge_threshold: float) -> List[int]:
    x, y, width, height = grid_rect
    samples = []
    for row in range(GRID_SIZE):
        for col in range(GRID_SIZE):
            cell_x0 = x + int(round(col * width / GRID_SIZE))
            cell_x1 = x + int(round((col + 1) * width / GRID_SIZE))
            cell_y0 = y + int(round(row * height / GRID_SIZE))
            cell_y1 = y + int(round((row + 1) * height / GRID_SIZE))
            pad_x = max(1, int((cell_x1 - cell_x0) * 0.33))
            pad_y = max(1, int((cell_y1 - cell_y0) * 0.33))
            roi = frame[cell_y0 + pad_y : cell_y1 - pad_y, cell_x0 + pad_x : cell_x1 - pad_x]
            samples.append(sample_cell_color(roi))

    sample_array = np.float32(samples)
    return detect_area_map_from_samples(sample_array, merge_threshold)


def pack_player_board(cows: List[int]) -> int:
    value = 0
    for idx, cow in enumerate(cows):
        if cow:
            value |= 1 << idx
    return value


def pack_area_map(area_map: List[int]) -> int:
    value = 0
    for idx, area_id in enumerate(area_map):
        value |= (area_id & 0xF) << (idx * 4)
    return value


def print_matrix(title: str, values: List[int]) -> None:
    print(title)
    for row in range(GRID_SIZE):
        line = values[row * GRID_SIZE : (row + 1) * GRID_SIZE]
        print(" ".join(str(v) for v in line))


def print_fpga_data(cows: List[int], area_map: List[int], source: str) -> None:
    player_value = pack_player_board(cows)
    area_value = pack_area_map(area_map)
    cow_cells = [(idx // GRID_SIZE, idx % GRID_SIZE) for idx, cow in enumerate(cows) if cow]

    print("\n" + "=" * 72)
    print(f"Source: {source}")
    print_matrix("Detected player_board matrix, 1=cow:", cows)
    print_matrix("area_map matrix:", area_map)
    print(f"Cow cells (row, col): {cow_cells}")
    print("")
    print(f"player_board Verilog: 100'h{player_value:025x}")
    print(f"player_board binary [99:0]: {player_value:0100b}")
    print(f"player_board LSB row-major bits: {''.join(str(x) for x in cows)}")
    print("")
    print(f"area_map Verilog: 400'h{area_value:0100x}")
    print(f"area_map nibble row-major: {''.join(f'{x:x}' for x in area_map)}")
    print("=" * 72)


def save_area_map(path: Path, area_map: List[int]) -> None:
    rows = [area_map[row * GRID_SIZE : (row + 1) * GRID_SIZE] for row in range(GRID_SIZE)]
    path.write_text(json.dumps(rows, indent=2))
    print(f"Saved area map JSON: {path}")


def print_area_map_data(area_map: List[int], source: str) -> None:
    area_value = pack_area_map(area_map)
    print("\n" + "=" * 72)
    print(f"Source: {source}")
    print_matrix("Detected color-block area_map matrix:", area_map)
    print("")
    print(f"area_map Verilog: 400'h{area_value:0100x}")
    print(f"area_map nibble row-major: {''.join(f'{x:x}' for x in area_map)}")
    print("=" * 72)


def format_fpga_bmap_command(cows: List[int], area_map: List[int]) -> str:
    if len(cows) != GRID_SIZE * GRID_SIZE:
        raise ValueError("player_board must contain 100 cells")
    if len(area_map) != GRID_SIZE * GRID_SIZE:
        raise ValueError("area_map must contain 100 cells")
    if any(cell < 0 or cell > 15 for cell in area_map):
        raise ValueError("area ids must fit in 4 bits: 0..15")

    player_bits = "".join("1" if cow else "0" for cow in cows)
    area_nibbles = "".join(f"{area_id:x}" for area_id in area_map)
    return f"BMAP {player_bits} {area_nibbles}\n"


class FpgaJtagSender:
    def __init__(self, terminal_command: str, startup_delay: float, send_method: str):
        self.terminal_command = terminal_command
        self.startup_delay = startup_delay
        self.send_method = send_method
        self.post_send_wait = 5.0
        self.process: Optional[subprocess.Popen] = None

    def start(self) -> None:
        if self.process is not None and self.process.poll() is None:
            return

        command = shlex.split(self.terminal_command, posix=not sys.platform.startswith("win"))
        if not command:
            raise RuntimeError("--nios2-terminal-cmd cannot be empty")

        self.process = subprocess.Popen(
            command,
            stdin=subprocess.PIPE,
            text=True,
            bufsize=1,
        )
        print(f"Started FPGA JTAG sender: {self.terminal_command}")
        if self.startup_delay > 0:
            print(f"Waiting {self.startup_delay:.1f}s for Nios to finish USB/JTAG UART startup...")
            time.sleep(self.startup_delay)

    def send_command(self, command: str) -> None:
        if self.send_method == "cygwin-pipe":
            self.send_command_cygwin_pipe(command)
            return
        if self.send_method == "keyboard":
            self.send_command_keyboard(command)
            return

        self.start()
        if self.process is None or self.process.stdin is None:
            raise RuntimeError("FPGA sender did not expose stdin")
        self.process.stdin.write(command)
        self.process.stdin.flush()
        print("Wrote current 10x10 map to nios2-terminal.")
        print("Check for Nios message: [BULLPEN HOST] Loaded 10x10 map and started solver.")
        time.sleep(self.post_send_wait)

    def send_command_cygwin_pipe(self, command: str) -> None:
        parts = command.strip().split()
        if len(parts) != 3 or parts[0] != "BMAP":
            raise RuntimeError("FPGA command must be: BMAP <100 bits> <100 nibbles>")

        player_bits = parts[1]
        area_nibbles = parts[2]
        script_path = Path(__file__).with_name("send_bmap_cygwin.sh")
        env = os.environ.copy()
        env["NIOS2_TERMINAL_CMD"] = self.terminal_command
        env["WAIT_BEFORE"] = f"{max(self.startup_delay, 0.0):.3f}"
        env["WAIT_AFTER"] = f"{self.post_send_wait:.3f}"

        print(f"Started FPGA JTAG sender via Cygwin pipe: {self.terminal_command}")
        subprocess.run(
            ["bash", str(script_path), area_nibbles, player_bits],
            check=True,
            env=env,
        )
        print("Cygwin pipe sender finished.")
        print("Check for Nios message: [BULLPEN HOST] Loaded 10x10 map and started solver.")

    def send_command_keyboard(self, command: str) -> None:
        parts = command.strip().split()
        if len(parts) != 3 or parts[0] != "BMAP":
            raise RuntimeError("FPGA command must be: BMAP <100 bits> <100 nibbles>")

        player_bits = parts[1]
        area_nibbles = parts[2]
        script_path = Path(__file__).with_name("send_bmap_keyboard.py")
        print("Sending FPGA BMAP by keyboard paste.")
        print("Focus the running nios2-terminal window before the countdown ends.")
        subprocess.run(
            [
                sys.executable,
                str(script_path),
                "--area",
                area_nibbles,
                "--players",
                player_bits,
                "--delay",
                f"{max(self.startup_delay, 0.0):.3f}",
            ],
            check=True,
        )
        print("Keyboard sender finished.")
        print("Check for Nios message: [BULLPEN HOST] Loaded 10x10 map and started solver.")

    def send_map(self, cows: List[int], area_map: List[int]) -> str:
        command = format_fpga_bmap_command(cows, area_map)
        self.send_command(command)
        return command

    def close(self) -> None:
        if self.process is None:
            return
        if self.process.poll() is None:
            self.process.terminate()
        self.process = None


def draw_original_overlay(frame: np.ndarray, state: AppState) -> np.ndarray:
    view = frame.copy()
    for idx, point in enumerate(state.corners):
        cv2.circle(view, point, 6, (0, 255, 255), -1)
        cv2.putText(
            view,
            str(idx + 1),
            (point[0] + 8, point[1] - 8),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.7,
            (0, 255, 255),
            2,
            cv2.LINE_AA,
        )

    if state.calibrated:
        cv2.polylines(view, [np.array(state.corners, dtype=np.int32)], True, (0, 255, 0), 2)
    else:
        labels = ["top-left", "top-right", "bottom-right", "bottom-left"]
        next_label = labels[len(state.corners)]
        cv2.putText(
            view,
            f"Click board corner: {next_label}",
            (20, 40),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.8,
            (0, 255, 255),
            2,
            cv2.LINE_AA,
        )
    return view


def draw_warped_overlay(warped: np.ndarray, cows: List[int], area_map: List[int]) -> np.ndarray:
    view = warped.copy()
    for i in range(GRID_SIZE + 1):
        pos = i * CELL_SIZE
        cv2.line(view, (pos, 0), (pos, WARP_SIZE), (255, 255, 255), 1)
        cv2.line(view, (0, pos), (WARP_SIZE, pos), (255, 255, 255), 1)

    for row in range(GRID_SIZE):
        for col in range(GRID_SIZE):
            idx = row * GRID_SIZE + col
            x = col * CELL_SIZE
            y = row * CELL_SIZE
            color = (0, 0, 255) if cows[idx] else (0, 180, 0)
            cv2.rectangle(view, (x + 2, y + 2), (x + CELL_SIZE - 2, y + CELL_SIZE - 2), color, 2)
            cv2.putText(
                view,
                str(area_map[idx]),
                (x + 6, y + 18),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.45,
                (255, 255, 0),
                1,
                cv2.LINE_AA,
            )
            if cows[idx]:
                cv2.putText(
                    view,
                    "COW",
                    (x + 18, y + CELL_SIZE // 2 + 8),
                    cv2.FONT_HERSHEY_SIMPLEX,
                    0.65,
                    (0, 0, 255),
                    2,
                    cv2.LINE_AA,
                )
    return view


def draw_fixed_grid_overlay(frame: np.ndarray, grid_rect: Rect, area_map: List[int]) -> np.ndarray:
    view = frame.copy()
    x, y, width, height = grid_rect
    for i in range(GRID_SIZE + 1):
        px = x + int(round(i * width / GRID_SIZE))
        py = y + int(round(i * height / GRID_SIZE))
        cv2.line(view, (px, y), (px, y + height), (0, 255, 0), 1)
        cv2.line(view, (x, py), (x + width, py), (0, 255, 0), 1)

    for row in range(GRID_SIZE):
        for col in range(GRID_SIZE):
            idx = row * GRID_SIZE + col
            cell_x = x + int(round(col * width / GRID_SIZE))
            cell_y = y + int(round(row * height / GRID_SIZE))
            cv2.putText(
                view,
                str(area_map[idx]),
                (cell_x + 4, cell_y + 15),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.45,
                (255, 255, 0),
                1,
                cv2.LINE_AA,
            )
    return view


def handle_mouse(event: int, x: int, y: int, _flags: int, state: AppState) -> None:
    if event != cv2.EVENT_LBUTTONDOWN:
        return

    if state.mouse_window == "iPad capture":
        if not state.calibrated:
            state.corners.append((x, y))
            print(f"Corner {len(state.corners)} = ({x}, {y})")
            if state.calibrated:
                save_calibration(state)
        return

    if state.mouse_window == "Warped board" and state.calibrated:
        row = min(max(y // CELL_SIZE, 0), GRID_SIZE - 1)
        col = min(max(x // CELL_SIZE, 0), GRID_SIZE - 1)
        idx = row * GRID_SIZE + col
        state.manual_overrides[idx] = 0 if state.latest_cows[idx] else 1
        print(f"Manual override cell ({row}, {col}) -> {state.manual_overrides[idx]}")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Detect Bullpen grid state for FPGA input.")
    parser.add_argument("--camera", default="0", help="OpenCV camera index or video path. Default: 0")
    parser.add_argument("--image", type=Path, default=None, help="Read one still image instead of camera/video")
    parser.add_argument("--screen", action="store_true", help="Capture pixels from the Mac screen")
    parser.add_argument("--region", default=None, help="Screen region x,y,w,h for --screen")
    parser.add_argument("--select-region", action="store_true", help="Drag-select screen region before capture")
    parser.add_argument(
        "--fixed-grid",
        default=None,
        help="Fixed 10x10 board rectangle x,y,w,h in the source frame; skips corner clicking/warping",
    )
    parser.add_argument(
        "--auto-grid",
        action="store_true",
        help="Auto-detect the board rectangle and split it into 10x10 cells",
    )
    parser.add_argument("--width", type=int, default=1280, help="Requested capture width")
    parser.add_argument("--height", type=int, default=720, help="Requested capture height")
    parser.add_argument("--print-every", type=float, default=1.0, help="Seconds between terminal prints")
    parser.add_argument("--dark-value", type=int, default=95, help="HSV V threshold for dark cow pixels")
    parser.add_argument("--dark-ratio", type=float, default=0.045, help="Minimum dark-pixel ratio per cell")
    parser.add_argument("--min-contour-area", type=int, default=90, help="Reject tiny dark objects/noise")
    parser.add_argument("--area-map-json", type=Path, default=None, help="Optional 10x10 area map JSON file")
    parser.add_argument("--color-area-map", action="store_true", help="Detect area ids from cell colors")
    parser.add_argument(
        "--color-merge-threshold",
        type=float,
        default=18.0,
        help="LAB distance threshold for merging adjacent same-color cells",
    )
    parser.add_argument("--map-only", action="store_true", help="Only generate area_map from color blocks")
    parser.add_argument("--save-map", type=Path, default=None, help="Optional path to save detected area_map JSON")
    parser.add_argument("--auto-corners", action="store_true", help="Automatically find board corners")
    parser.add_argument(
        "--corners",
        default=None,
        help="Manual board corners as x1,y1,x2,y2,x3,y3,x4,y4 in TL,TR,BR,BL order",
    )
    parser.add_argument("--once", action="store_true", help="Print once and exit after calibration/detection")
    parser.add_argument("--pause-after-map", action="store_true", help="Pause the debug window after map-only output")
    parser.add_argument("--save-debug", type=Path, default=None, help="Optional path to save warped overlay image")
    parser.add_argument(
        "--send-fpga",
        action="store_true",
        help="Send each changed 10x10 player_board/area_map to the Nios JTAG UART",
    )
    parser.add_argument(
        "--nios2-terminal-cmd",
        default="nios2-terminal",
        help="Command used for the JTAG UART bridge. Default: nios2-terminal",
    )
    parser.add_argument(
        "--fpga-send-delay",
        type=float,
        default=2.0,
        help="Seconds to wait after starting nios2-terminal before writing BMAP. Default: 2",
    )
    parser.add_argument(
        "--fpga-send-method",
        choices=("cygwin-pipe", "keyboard", "stdin"),
        default="cygwin-pipe",
        help="How to feed BMAP into nios2-terminal. keyboard pastes into an already-open terminal.",
    )
    parser.add_argument(
        "--calibration-file",
        type=Path,
        default=Path("Bullpen/opencv_calibration.json"),
        help="Where board-corner calibration is saved",
    )
    return parser.parse_args()


def open_capture(camera_arg: str, width: int, height: int) -> cv2.VideoCapture:
    source: int | str
    source = int(camera_arg) if camera_arg.isdigit() else camera_arg
    if isinstance(source, int) and sys.platform.startswith("win"):
        cap = cv2.VideoCapture(source, cv2.CAP_DSHOW)
    else:
        cap = cv2.VideoCapture(source)
    cap.set(cv2.CAP_PROP_FRAME_WIDTH, width)
    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, height)
    if not cap.isOpened():
        raise RuntimeError(f"Could not open capture source: {camera_arg}")
    return cap


def read_image(path: Path) -> np.ndarray:
    frame = cv2.imread(str(path))
    if frame is None:
        raise RuntimeError(f"Could not read image: {path}")
    return frame


def parse_region(region: Optional[str]) -> Optional[Tuple[int, int, int, int]]:
    if region is None:
        return None
    parts = [int(part.strip()) for part in region.split(",")]
    if len(parts) != 4:
        raise ValueError("--region must be formatted as x,y,w,h")
    x, y, width, height = parts
    if width <= 0 or height <= 0:
        raise ValueError("--region width and height must be positive")
    return x, y, width, height


def parse_corners(corners: Optional[str]) -> Optional[List[Point]]:
    if corners is None:
        return None

    parts = [int(part.strip()) for part in corners.split(",")]
    if len(parts) != 8:
        raise ValueError("--corners must be formatted as x1,y1,x2,y2,x3,y3,x4,y4")

    return [(parts[i], parts[i + 1]) for i in range(0, 8, 2)]


def capture_screen_frame(region: Optional[Tuple[int, int, int, int]]) -> np.ndarray:
    try:
        from PIL import ImageGrab
    except ImportError as exc:
        raise RuntimeError("Screen mode needs Pillow: python -m pip install pillow") from exc

    bbox = None
    if region is not None:
        x, y, width, height = region
        bbox = (x, y, x + width, y + height)

    image = ImageGrab.grab(bbox=bbox)
    rgb = np.array(image)
    return cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)


def select_screen_region() -> Optional[Tuple[int, int, int, int]]:
    frame = capture_screen_frame(None)
    view = frame.copy()
    scale = min(1.0, 1400.0 / max(view.shape[1], 1), 900.0 / max(view.shape[0], 1))
    if scale < 1.0:
        view = cv2.resize(view, None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA)

    roi = cv2.selectROI("Select iPad screen region, then press Enter", view, False, False)
    cv2.destroyWindow("Select iPad screen region, then press Enter")
    x, y, width, height = [int(v) for v in roi]
    if width == 0 or height == 0:
        return None

    return (
        int(x / scale),
        int(y / scale),
        int(width / scale),
        int(height / scale),
    )


def main() -> None:
    args = parse_args()
    fixed_area_map = load_area_map(args.area_map_json)
    state = AppState(args.calibration_file)
    state.use_color_area_map = args.color_area_map or args.map_only

    image_path = args.image
    if image_path is None:
        camera_path = Path(args.camera)
        if not args.screen and not args.camera.isdigit() and camera_path.suffix.lower() in IMAGE_EXTENSIONS:
            image_path = camera_path

    still_frame: Optional[np.ndarray] = None
    cap: Optional[cv2.VideoCapture] = None
    screen_region = parse_region(args.region)
    fixed_grid = parse_region(args.fixed_grid)
    manual_corners = parse_corners(args.corners)
    fpga_sender = (
        FpgaJtagSender(args.nios2_terminal_cmd, args.fpga_send_delay, args.fpga_send_method)
        if args.send_fpga
        else None
    )

    if args.screen:
        if args.select_region:
            selected_region = select_screen_region()
            if selected_region is None:
                raise RuntimeError("No screen region selected")
            screen_region = selected_region
            print(f"Selected screen region: {screen_region[0]},{screen_region[1]},{screen_region[2]},{screen_region[3]}")

        if args.auto_corners:
            frame = capture_screen_frame(screen_region)
            auto_corners = auto_detect_board_corners(frame)
            if auto_corners is None:
                print("Auto-corner detection failed. Please click TL, TR, BR, BL manually.")
            else:
                state.corners = auto_corners
                print(f"Auto corners: {state.corners}")
        else:
            load_calibration(state)
    elif image_path is not None:
        still_frame = read_image(image_path)
        if args.auto_corners:
            auto_corners = auto_detect_board_corners(still_frame)
            if auto_corners is None:
                print("Auto-corner detection failed. Please click TL, TR, BR, BL manually.")
            else:
                state.corners = auto_corners
                print(f"Auto corners: {state.corners}")
        else:
            load_calibration(state)
    else:
        load_calibration(state)
        cap = open_capture(args.camera, args.width, args.height)

    if manual_corners is not None:
        state.corners = manual_corners
        print(f"Using manual corners: {state.corners}")

    cv2.namedWindow("iPad capture", cv2.WINDOW_NORMAL)
    cv2.namedWindow("Warped board", cv2.WINDOW_NORMAL)

    def capture_mouse(event: int, x: int, y: int, flags: int, userdata: object) -> None:
        state.mouse_window = "iPad capture"
        handle_mouse(event, x, y, flags, state)

    def warped_mouse(event: int, x: int, y: int, flags: int, userdata: object) -> None:
        state.mouse_window = "Warped board"
        handle_mouse(event, x, y, flags, state)

    cv2.setMouseCallback("iPad capture", capture_mouse)
    cv2.setMouseCallback("Warped board", warped_mouse)

    last_print_time = 0.0
    last_player_value: Optional[int] = None
    last_fpga_command: Optional[str] = None

    print("OpenCV Bullpen capture started.")
    if args.auto_grid:
        print("Auto-grid mode: detecting the board border and splitting it into 10x10.")
    elif fixed_grid is not None:
        print(f"Fixed-grid mode: using board rectangle {fixed_grid[0]},{fixed_grid[1]},{fixed_grid[2]},{fixed_grid[3]}.")
    else:
        print("Click board corners on 'iPad capture': TL, TR, BR, BL.")
    print("Press p to print FPGA data, m for color map, r to recalibrate, a to toggle area mode, q to quit.")

    try:
        while True:
            if still_frame is not None:
                frame = still_frame.copy()
            elif args.screen:
                frame = capture_screen_frame(screen_region)
            else:
                assert cap is not None
                ok, frame = cap.read()
                if not ok:
                    raise RuntimeError("Capture ended or frame read failed")

            cows = [0] * (GRID_SIZE * GRID_SIZE)
            area_map = fixed_area_map

            active_grid = fixed_grid
            grid_source = "fixed-grid"
            if args.auto_grid:
                active_grid = auto_detect_board_rect(frame)
                grid_source = "auto-grid"
                if active_grid is None:
                    raise RuntimeError("Auto-grid detection failed: could not find board rectangle")
                print(
                    "Auto grid rectangle: "
                    f"{active_grid[0]},{active_grid[1]},{active_grid[2]},{active_grid[3]}"
                )

            if active_grid is not None and args.map_only:
                area_map = detect_area_map_by_fixed_grid(frame, active_grid, args.color_merge_threshold)
                debug_view = draw_fixed_grid_overlay(frame, active_grid, area_map)
                cv2.imshow("iPad capture", debug_view)
                if args.save_debug is not None:
                    cv2.imwrite(str(args.save_debug), debug_view)
                    print(f"Saved debug overlay: {args.save_debug}")
                print_area_map_data(area_map, f"{grid_source} color-block detection")
                if fpga_sender is not None:
                    last_fpga_command = fpga_sender.send_map(cows, area_map)
                if args.save_map is not None:
                    save_area_map(args.save_map, area_map)
                if args.pause_after_map:
                    print("Paused on fixed-grid overlay. Press any key in the image window to continue.")
                    cv2.waitKey(0)
                if args.once or still_frame is not None:
                    break
                args.map_only = False
                continue

            if state.calibrated:
                warped = perspective_warp(frame, state.corners)
                if args.map_only:
                    area_map = detect_area_map_by_color(warped, args.color_merge_threshold)
                    cows = [0] * (GRID_SIZE * GRID_SIZE)
                    cv2.imshow("Warped board", draw_warped_overlay(warped, cows, area_map))
                    if args.save_debug is not None:
                        cv2.imwrite(str(args.save_debug), draw_warped_overlay(warped, cows, area_map))
                        print(f"Saved debug overlay: {args.save_debug}")
                    print_area_map_data(area_map, "color-block detection")
                    if fpga_sender is not None:
                        last_fpga_command = fpga_sender.send_map(cows, area_map)
                    if args.save_map is not None:
                        save_area_map(args.save_map, area_map)
                    if args.pause_after_map:
                        print("Paused on warped grid overlay. Press any key in the image window to continue.")
                        cv2.waitKey(0)
                    if args.once or still_frame is not None:
                        break
                    args.map_only = False
                    continue

                detected_cows = detect_cows(
                    warped,
                    args.dark_value,
                    args.dark_ratio,
                    args.min_contour_area,
                )
                cows = apply_manual_overrides(detected_cows, state.manual_overrides)
                state.latest_cows = cows
                if state.use_color_area_map:
                    area_map = detect_area_map_by_color(warped, args.color_merge_threshold)

                cv2.imshow("Warped board", draw_warped_overlay(warped, cows, area_map))
                if args.save_debug is not None:
                    cv2.imwrite(str(args.save_debug), draw_warped_overlay(warped, cows, area_map))
                    print(f"Saved debug overlay: {args.save_debug}")
                    args.save_debug = None

                now = time.time()
                player_value = pack_player_board(cows)
                fpga_command = format_fpga_bmap_command(cows, area_map)
                changed = player_value != last_player_value or fpga_command != last_fpga_command
                if changed or (now - last_print_time >= args.print_every):
                    print_fpga_data(
                        cows,
                        area_map,
                        "color areas" if state.use_color_area_map else "fixed project area map",
                    )
                    if fpga_sender is not None and fpga_command != last_fpga_command:
                        fpga_sender.send_command(fpga_command)
                    last_print_time = now
                    last_player_value = player_value
                    last_fpga_command = fpga_command
                    if args.once:
                        break

            cv2.imshow("iPad capture", draw_original_overlay(frame, state))

            key = cv2.waitKey(1) & 0xFF
            if key in (ord("q"), 27):
                break
            if key == ord("p") and state.calibrated:
                print_fpga_data(
                    cows,
                    area_map,
                    "color areas" if state.use_color_area_map else "fixed project area map",
                )
                if fpga_sender is not None:
                    last_fpga_command = fpga_sender.send_map(cows, area_map)
            elif key == ord("m") and state.calibrated:
                current_color_map = detect_area_map_by_color(warped, args.color_merge_threshold)
                print_area_map_data(current_color_map, "current frame color-block detection")
                if fpga_sender is not None:
                    last_fpga_command = fpga_sender.send_map(cows, current_color_map)
                if args.save_map is not None:
                    save_area_map(args.save_map, current_color_map)
            elif key == ord("r"):
                state.corners = []
                state.manual_overrides.clear()
                state.latest_cows = [0] * (GRID_SIZE * GRID_SIZE)
                last_player_value = None
                last_fpga_command = None
                print("Calibration reset. Click TL, TR, BR, BL again.")
            elif key == ord("x"):
                state.manual_overrides.clear()
                last_player_value = None
                last_fpga_command = None
                print("Manual cow overrides cleared.")
            elif key == ord("a"):
                state.use_color_area_map = not state.use_color_area_map
                mode = "color-clustered area map" if state.use_color_area_map else "fixed project area map"
                print(f"Area mode: {mode}")
    finally:
        if cap is not None:
            cap.release()
        if fpga_sender is not None:
            fpga_sender.close()
        cv2.destroyAllWindows()


if __name__ == "__main__":
    main()
