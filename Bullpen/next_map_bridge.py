#!/usr/bin/env python3
"""Watch for VGA NEXT clicks and send a freshly captured iPad map to Nios."""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_TERMINAL = Path(r"C:\altera\15.0\quartus\bin64\nios2-terminal.exe")
DEFAULT_CYGWIN_BASH = Path(r"C:\altera\15.0\quartus\bin64\cygwin\bin\bash.exe")
CYGWIN_TERMINAL = "/cygdrive/c/altera/15.0/quartus/bin64/nios2-terminal.exe --flush --quit-after=8"
CYGWIN_PATH = (
    "/cygdrive/c/altera/15.0/nios2eds/bin:"
    "/cygdrive/c/altera/15.0/quartus/bin64:"
    "/cygdrive/c/altera/15.0/quartus/bin64/cygwin/bin:"
    "/cygdrive/c/altera/15.0/nios2eds/sdk2/bin:"
    "/cygdrive/c/altera/15.0/nios2eds/bin/gnu/H-x86_64-mingw32/bin:"
    "/cygdrive/c/altera/15.0/nios2eds/bin/gnu/H-x86_64-mingw32/libexec/gcc/nios2-elf/4.9.1:$PATH"
)


def to_cygwin_path(path: Path) -> str:
    resolved = path.resolve()
    drive = resolved.drive.rstrip(":").lower()
    rest = resolved.as_posix()[3:] if resolved.drive else resolved.as_posix()
    if not drive:
        return rest
    return f"/cygdrive/{drive}/{rest}"


CYGWIN_ROOT = to_cygwin_path(ROOT)


def flatten_area_map(path: Path) -> str:
    rows = json.loads(path.read_text())
    cells = [int(cell) for row in rows for cell in row]
    if len(cells) != 100:
        raise ValueError(f"area map must contain 100 cells, got {len(cells)}")
    if any(cell < 0 or cell > 15 for cell in cells):
        raise ValueError("area ids must fit in one hex nibble")
    return "".join(f"{cell:x}" for cell in cells)


def capture_area(args: argparse.Namespace) -> str:
    cmd = [
        sys.executable,
        str(ROOT / "Bullpen" / "opencv_fpga_capture.py"),
        "--camera",
        args.camera,
        "--width",
        str(args.width),
        "--height",
        str(args.height),
        "--map-only",
        "--once",
        "--save-map",
        str(args.save_map),
        "--save-debug",
        str(args.save_debug),
    ]

    if args.fixed_grid:
        cmd.extend(["--fixed-grid", args.fixed_grid])
    else:
        cmd.append("--auto-grid")

    print("[next-map] Capturing iPad map...")
    subprocess.run(cmd, cwd=ROOT, check=True)
    return flatten_area_map(args.save_map)


def stop_terminal(proc: subprocess.Popen[str] | None) -> None:
    if proc is None or proc.poll() is not None:
        return
    proc.terminate()
    try:
        proc.wait(timeout=3)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait(timeout=3)


def start_terminal(args: argparse.Namespace) -> subprocess.Popen[str]:
    proc = subprocess.Popen(
        [args.nios2_terminal_cmd],
        cwd=ROOT,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
        bufsize=1,
    )
    print(f"[next-map] Listening with {args.nios2_terminal_cmd}", flush=True)
    return proc


def send_bmap_cygwin(area: str, args: argparse.Namespace) -> None:
    players = "0" * 100
    bash = str(args.cygwin_bash)
    cygwin_bash = to_cygwin_path(args.cygwin_bash)
    script = (
        f"export NIOS2_TERMINAL_CMD='{CYGWIN_TERMINAL}'; "
        f"export WAIT_BEFORE='{args.send_wait_before:.3f}'; "
        f"export WAIT_AFTER='{args.send_wait_after:.3f}'; "
        f"cd '{CYGWIN_ROOT}'; "
        f"'{cygwin_bash}' Bullpen/send_bmap_cygwin.sh '{area}' '{players}'"
    )
    print(f"[next-map] Sending BMAP area: {area}", flush=True)
    subprocess.run([bash, "--noprofile", "--norc", "-lc", script], cwd=ROOT, check=True)


def run_bash(script: str, args: argparse.Namespace) -> None:
    subprocess.run(
        [str(args.cygwin_bash), "--noprofile", "--norc", "-lc", script],
        cwd=ROOT,
        check=True,
    )


def rebuild_and_download_elf(args: argparse.Namespace) -> None:
    print("[next-map] Updating generated Nios header...", flush=True)
    subprocess.run(
        [
            sys.executable,
            str(ROOT / "Bullpen" / "generate_nios_map_header.py"),
            "--map-json",
            str(args.save_map),
        ],
        cwd=ROOT,
        check=True,
    )

    print("[next-map] Rebuilding Nios ELF...", flush=True)
    run_bash(
        "export PATH='" + CYGWIN_PATH + "'; "
        "cd '" + CYGWIN_ROOT + "/DE2_115_NIOS_HOST_MOUSE_VGA/software/DE2_115_NIOS_HOST_MOUSE_VGA'; "
        "make clean; "
        "make DISABLE_STACKREPORT=1",
        args,
    )

    print("[next-map] Downloading refreshed ELF...", flush=True)
    download_script = (
        "export PATH='" + CYGWIN_PATH + "'; "
        "tmp_dir=$(mktemp -d); "
        "cp '" + CYGWIN_ROOT + "/DE2_115_NIOS_HOST_MOUSE_VGA/software/DE2_115_NIOS_HOST_MOUSE_VGA/DE2_115_NIOS_HOST_MOUSE_VGA.elf' \"$tmp_dir/app.elf\"; "
        "tr -d '\\r' < /cygdrive/c/altera/15.0/nios2eds/bin/nios2-download > \"$tmp_dir/nios2-download-lf.sh\"; "
        "chmod +x \"$tmp_dir/nios2-download-lf.sh\"; "
        "cd \"$tmp_dir\"; "
        "./nios2-download-lf.sh -g app.elf; "
        "rc=$?; "
        "cd /; "
        "rm -rf \"$tmp_dir\"; "
        "exit $rc"
    )
    run_bash(download_script, args)


def update_fpga_map(args: argparse.Namespace) -> None:
    area = capture_area(args)
    if args.update_method == "bmap":
        send_bmap_cygwin(area, args)
    else:
        rebuild_and_download_elf(args)


def parse_args() -> argparse.Namespace:
    terminal = str(DEFAULT_TERMINAL if DEFAULT_TERMINAL.exists() else "nios2-terminal")
    parser = argparse.ArgumentParser(description="Bridge VGA NEXT clicks to live iPad map capture.")
    parser.add_argument("--camera", default="0")
    parser.add_argument("--width", type=int, default=640)
    parser.add_argument("--height", type=int, default=480)
    parser.add_argument("--fixed-grid", default=None, help="Optional x,y,w,h fixed grid instead of auto-grid")
    parser.add_argument("--save-map", type=Path, default=ROOT / "Bullpen" / "live_area_map_auto_grid.json")
    parser.add_argument("--save-debug", type=Path, default=ROOT / "Bullpen" / "live_debug_auto_grid.jpg")
    parser.add_argument("--nios2-terminal-cmd", default=terminal)
    parser.add_argument("--cygwin-bash", type=Path, default=DEFAULT_CYGWIN_BASH)
    parser.add_argument("--send-wait-before", type=float, default=1.0)
    parser.add_argument("--send-wait-after", type=float, default=5.0)
    parser.add_argument(
        "--update-method",
        choices=("elf", "bmap"),
        default="elf",
        help="elf rebuilds/downloads the Nios app after capture; bmap tries live JTAG UART text send",
    )
    parser.add_argument("--send-initial", action="store_true", help="Capture and send one map immediately on startup")
    parser.add_argument("--exit-after-initial", action="store_true", help="Exit after --send-initial completes")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    proc: subprocess.Popen[str] | None = None

    print("[next-map] Click the VGA NEXT button to capture and send a fresh map.", flush=True)

    try:
        if args.send_initial:
            update_fpga_map(args)
            if args.exit_after_initial:
                return 0

        proc = start_terminal(args)
        while True:
            if proc.stdout is None:
                raise RuntimeError("nios2-terminal stdout is not available")

            line = proc.stdout.readline()
            if line == "":
                rc = proc.poll()
                if rc is not None:
                    print(f"[next-map] nios2-terminal exited with code {rc}; restarting.", flush=True)
                    proc = start_terminal(args)
                    continue
                continue

            print(line, end="")
            if "[BULLPEN HOST] NEXT requested" not in line:
                continue

            try:
                stop_terminal(proc)
                update_fpga_map(args)
                proc = start_terminal(args)
            except Exception as exc:  # Keep the bridge alive after a bad capture.
                print(f"[next-map] ERROR: {exc}", file=sys.stderr, flush=True)
                if proc is None or proc.poll() is not None:
                    proc = start_terminal(args)
    finally:
        stop_terminal(proc)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
