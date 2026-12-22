#!/usr/bin/env bash
# Teleoperate while logging leader-arm voltage/current and camera frame ages to outputs/diagnostics/*.csv.
# Stops a few seconds after the first camera stall (or Ctrl+C). Example: scripts/diagnose_power.sh --teleop_time_s=300
set -euo pipefail
cd "$(dirname "$0")/.."
source "${CONFIG:-scripts/config_top.sh}"

uv run python scripts/diagnose_power.py \
  "${ROBOT_ARGS[@]}" \
  "${TELEOP_ARGS[@]}" \
  --fps="${CONTROL_FPS}" \
  "$@"
