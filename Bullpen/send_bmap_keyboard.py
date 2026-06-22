#!/usr/bin/env python3
"""Paste a BMAP command into an already-open nios2-terminal window.

This works around Quartus 15 nios2-terminal not forwarding stdin pipes to the
target JTAG UART on this Windows/Cygwin setup.
"""

from __future__ import annotations

import argparse
import ctypes
import sys
import time
import tkinter as tk


DEFAULT_AREA = (
    "0111122333011112233300010223330000023333400005333340666557334466855777446988577749998888884999888888"
)

VK_CONTROL = 0x11
VK_SHIFT = 0x10
VK_INSERT = 0x2D
VK_RETURN = 0x0D
VK_V = 0x56
KEYEVENTF_KEYUP = 0x0002


def validate(area: str, players: str) -> str:
    area = area.strip().lower()
    players = players.strip()
    if len(area) != 100 or any(ch not in "0123456789abcdef" for ch in area):
        raise ValueError(f"area map must be exactly 100 hex nibbles, got {len(area)}")
    if len(players) != 100 or any(ch not in "01" for ch in players):
        raise ValueError(f"players must be exactly 100 bits, got {len(players)}")
    return f"BMAP {players} {area}"


def set_clipboard(text: str) -> None:
    root = tk.Tk()
    root.withdraw()
    root.clipboard_clear()
    root.clipboard_append(text)
    root.update()
    root.destroy()


def key_down(vk: int) -> None:
    ctypes.windll.user32.keybd_event(vk, 0, 0, 0)


def key_up(vk: int) -> None:
    ctypes.windll.user32.keybd_event(vk, 0, KEYEVENTF_KEYUP, 0)


def tap(vk: int) -> None:
    key_down(vk)
    time.sleep(0.03)
    key_up(vk)
    time.sleep(0.05)


def paste(paste_key: str) -> None:
    if paste_key == "ctrl-v":
        key_down(VK_CONTROL)
        tap(VK_V)
        key_up(VK_CONTROL)
    elif paste_key == "shift-insert":
        key_down(VK_SHIFT)
        tap(VK_INSERT)
        key_up(VK_SHIFT)
    else:
        raise ValueError(f"unknown paste key: {paste_key}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Paste BMAP into a focused nios2-terminal.")
    parser.add_argument("--area", default=DEFAULT_AREA, help="100-nibble row-major area map")
    parser.add_argument("--players", default="0" * 100, help="100-bit player/cow map")
    parser.add_argument("--delay", type=float, default=5.0, help="Seconds to focus nios2-terminal before paste")
    parser.add_argument("--paste-key", choices=("shift-insert", "ctrl-v"), default="shift-insert")
    parser.add_argument("--chunk-size", type=int, default=12, help="Paste this many characters per chunk")
    parser.add_argument("--chunk-delay", type=float, default=0.20, help="Seconds between paste chunks")
    parser.add_argument("--no-enter", action="store_true", help="Paste only; do not press Enter")
    args = parser.parse_args()

    if not sys.platform.startswith("win"):
        raise RuntimeError("keyboard paste sender is only implemented for Windows")

    command = validate(args.area, args.players)
    print(f"[keyboard] command length without newline: {len(command)}")
    print(f"[keyboard] area: {args.area}")
    print("[keyboard] Focus/click the nios2-terminal window that shows Waiting for BMAP.")
    for remaining in range(int(args.delay), 0, -1):
        print(f"[keyboard] paste in {remaining}...")
        time.sleep(1)
    extra = args.delay - int(args.delay)
    if extra > 0:
        time.sleep(extra)

    chunk_size = max(1, args.chunk_size)
    chunks = [command[i : i + chunk_size] for i in range(0, len(command), chunk_size)]
    print(f"[keyboard] pasting {len(chunks)} chunks of up to {chunk_size} chars.")
    for idx, chunk in enumerate(chunks, 1):
        set_clipboard(chunk)
        paste(args.paste_key)
        print(f"[keyboard] chunk {idx}/{len(chunks)} sent")
        time.sleep(max(0.0, args.chunk_delay))

    if not args.no_enter:
        time.sleep(0.1)
        tap(VK_RETURN)
    print("[keyboard] paste sent.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
