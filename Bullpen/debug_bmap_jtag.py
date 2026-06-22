#!/usr/bin/env python3
"""Send one fixed BMAP command to the Nios JTAG UART and log the exchange."""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
import threading
import time
from pathlib import Path


DEFAULT_AREA = (
    "0111122333011112233300010223330000023333400005333340666557334466855777446988577749998888884999888888"
)


def build_command(area: str, players: str) -> str:
    area = area.strip().lower()
    players = players.strip()
    if len(area) != 100 or any(ch not in "0123456789abcdef" for ch in area):
        raise ValueError("area map must be exactly 100 hex nibbles")
    if len(players) != 100 or any(ch not in "01" for ch in players):
        raise ValueError("players must be exactly 100 bits")
    return f"BMAP {players} {area}"


def reader_thread(proc: subprocess.Popen[str], log_path: Path, seen: dict[str, bool]) -> None:
    with log_path.open("w", encoding="utf-8", errors="replace") as log:
        assert proc.stdout is not None
        for line in proc.stdout:
            sys.stdout.write(line)
            sys.stdout.flush()
            log.write(line)
            log.flush()
            if "[BULLPEN HOST] Ready" in line or "[BULLPEN HOST] Waiting" in line:
                seen["ready"] = True
            if "[BULLPEN HOST] Loaded 10x10 map" in line:
                seen["loaded"] = True
            if "[BULLPEN HOST] RX" in line:
                seen["rx"] = True


def send_text(stdin, text: str, char_delay: float) -> None:
    if char_delay <= 0:
        stdin.write(text)
        stdin.flush()
        return
    for ch in text:
        stdin.write(ch)
        stdin.flush()
        time.sleep(char_delay)


def main() -> int:
    parser = argparse.ArgumentParser(description="Debug BMAP delivery over nios2-terminal.")
    parser.add_argument("--area", default=DEFAULT_AREA, help="100-nibble row-major area map")
    parser.add_argument("--players", default="0" * 100, help="100-bit player/cow map")
    parser.add_argument("--nios2-terminal-cmd", default="nios2-terminal")
    parser.add_argument("--method", choices=("cygwin-pipe", "stdin"), default="cygwin-pipe")
    parser.add_argument("--wait-ready", type=float, default=6.0)
    parser.add_argument("--after-send", type=float, default=8.0)
    parser.add_argument("--char-delay", type=float, default=0.01)
    parser.add_argument("--newline", choices=["lf", "crlf", "cr"], default="lf")
    parser.add_argument("--log", default="bmap_jtag_debug.log")
    args = parser.parse_args()

    newline = {"lf": "\n", "crlf": "\r\n", "cr": "\r"}[args.newline]
    command = build_command(args.area, args.players)
    full_command = command + newline
    log_path = Path(args.log)
    seen = {"ready": False, "loaded": False, "rx": False}

    print(f"[debug] command length without newline: {len(command)}")
    print(f"[debug] area: {args.area}")
    print(f"[debug] log: {log_path.resolve()}")

    if args.method == "cygwin-pipe":
        script_path = Path(__file__).with_name("send_bmap_cygwin.sh")
        env = os.environ.copy()
        env["NIOS2_TERMINAL_CMD"] = args.nios2_terminal_cmd
        env["WAIT_BEFORE"] = f"{max(args.wait_ready, 0.0):.3f}"
        env["WAIT_AFTER"] = f"{max(args.after_send, 0.0):.3f}"
        proc = subprocess.Popen(
            ["bash", str(script_path), args.area, args.players],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            encoding="utf-8",
            errors="replace",
            bufsize=1,
            env=env,
        )
        thread = threading.Thread(target=reader_thread, args=(proc, log_path, seen), daemon=True)
        thread.start()
        proc.wait()
        thread.join(timeout=1.0)
        if seen["loaded"]:
            print("[debug] SUCCESS: Nios reported Loaded 10x10 map.")
            return 0
        if seen["rx"]:
            print("[debug] PARTIAL: Nios saw RX bytes but did not load BMAP.")
            return 3
        print("[debug] FAIL: no Nios RX/Loaded message was observed.")
        return 4

    proc = subprocess.Popen(
        args.nios2_terminal_cmd,
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
        bufsize=1,
    )

    thread = threading.Thread(target=reader_thread, args=(proc, log_path, seen), daemon=True)
    thread.start()

    deadline = time.time() + args.wait_ready
    while time.time() < deadline and not seen["ready"] and proc.poll() is None:
        time.sleep(0.1)

    if proc.poll() is not None:
        print(f"[debug] nios2-terminal exited early with code {proc.returncode}")
        return 2

    if not seen["ready"]:
        print("[debug] Ready/Waiting was not seen before send; sending anyway.")

    assert proc.stdin is not None
    print("[debug] sending BMAP now")
    print(f"[debug] BMAP preview: {command[:32]} ... {command[-32:]}")
    send_text(proc.stdin, full_command, args.char_delay)
    print("[debug] send complete; waiting for Nios response")

    deadline = time.time() + args.after_send
    while time.time() < deadline and not seen["loaded"] and proc.poll() is None:
        time.sleep(0.1)

    if seen["loaded"]:
        print("[debug] SUCCESS: Nios reported Loaded 10x10 map.")
        rc = 0
    elif seen["rx"]:
        print("[debug] PARTIAL: Nios saw RX bytes but did not load BMAP.")
        rc = 3
    else:
        print("[debug] FAIL: no Nios RX/Loaded message was observed.")
        rc = 4

    if proc.poll() is None:
        proc.terminate()
    return rc


if __name__ == "__main__":
    raise SystemExit(main())
