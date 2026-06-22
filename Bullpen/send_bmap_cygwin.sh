#!/usr/bin/env bash
set -euo pipefail

export PATH="/cygdrive/c/altera/15.0/quartus/bin64/cygwin/bin:${PATH:-}"

AREA="${1:-0111122333011112233300010223330000023333400005333340666557334466855777446988577749998888884999888888}"
PLAYERS="${2:-0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000}"
TERMINAL_CMD="${NIOS2_TERMINAL_CMD:-nios2-terminal}"
WAIT_BEFORE="${WAIT_BEFORE:-2}"
WAIT_AFTER="${WAIT_AFTER:-8}"

if [ "${#AREA}" -ne 100 ]; then
  echo "[send_bmap_cygwin] AREA must be exactly 100 nibbles, got ${#AREA}" >&2
  exit 2
fi

if [ "${#PLAYERS}" -ne 100 ]; then
  echo "[send_bmap_cygwin] PLAYERS must be exactly 100 bits, got ${#PLAYERS}" >&2
  exit 2
fi

CMD="BMAP ${PLAYERS} ${AREA}"

echo "[send_bmap_cygwin] command length without newline: ${#CMD}"
echo "[send_bmap_cygwin] area: ${AREA}"
echo "[send_bmap_cygwin] launching: ${TERMINAL_CMD}"

{
  sleep "${WAIT_BEFORE}"
  printf '%s\n' "${CMD}"
  sleep "${WAIT_AFTER}"
} | ${TERMINAL_CMD}
