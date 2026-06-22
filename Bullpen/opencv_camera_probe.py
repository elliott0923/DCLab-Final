#!/usr/bin/env python3
"""
Probe camera-like video sources with OpenCV.

Use this after connecting a USB camera or HDMI capture card. On Windows, the
script uses DirectShow so common USB HDMI capture cards are easier to detect.

Examples:
    python Bullpen/opencv_camera_probe.py
    python Bullpen/opencv_camera_probe.py --max-index 10 --show
"""

from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path

import cv2


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Scan OpenCV camera indexes.")
    parser.add_argument("--max-index", type=int, default=8, help="Scan indexes 0..N")
    parser.add_argument("--warmup", type=int, default=30, help="Frames to discard before saving")
    parser.add_argument("--show", action="store_true", help="Show each working source in a window")
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path("Bullpen/camera_probe"),
        help="Where preview images are saved",
    )
    return parser.parse_args()


def probe_index(index: int, warmup: int, out_dir: Path, show: bool) -> bool:
    if sys.platform.startswith("win"):
        backend = cv2.CAP_DSHOW
    elif sys.platform == "darwin":
        backend = cv2.CAP_AVFOUNDATION
    else:
        backend = cv2.CAP_ANY

    cap = cv2.VideoCapture(index, backend)
    if not cap.isOpened():
        cap.release()
        print(f"[{index}] not opened")
        return False

    ok = False
    frame = None
    for _ in range(max(warmup, 1)):
        ok, frame = cap.read()
        if ok and frame is not None:
            time.sleep(0.02)

    if not ok or frame is None:
        cap.release()
        print(f"[{index}] opened but no frame")
        return False

    height, width = frame.shape[:2]
    fps = cap.get(cv2.CAP_PROP_FPS)
    out_dir.mkdir(parents=True, exist_ok=True)
    preview_path = out_dir / f"index_{index}_{width}x{height}.jpg"
    cv2.imwrite(str(preview_path), frame)

    print(f"[{index}] OK  {width}x{height}  fps={fps:.2f}  preview={preview_path}")

    if show:
        window = f"camera index {index}"
        cv2.imshow(window, frame)
        print(f"    showing index {index}; press any key in the image window")
        cv2.waitKey(0)
        try:
            cv2.destroyWindow(window)
        except cv2.error:
            pass

    cap.release()
    return True


def main() -> None:
    args = parse_args()
    print("Scanning OpenCV camera indexes...")
    working = []
    for index in range(args.max_index + 1):
        if probe_index(index, args.warmup, args.out_dir, args.show):
            working.append(index)

    print("")
    if working:
        print(f"Working indexes: {working}")
        print("Try the Bullpen detector with one of them, for example:")
        print(f"python Bullpen/opencv_fpga_capture.py --camera {working[-1]} --auto-corners --color-area-map")
    else:
        print("No OpenCV-readable source found.")
        print("If QuickTime can see the iPad but this cannot, macOS is not exposing that source as a normal OpenCV camera.")


if __name__ == "__main__":
    main()
