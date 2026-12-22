#!/usr/bin/env bash
# Teleoperate the two OMX followers with the two OMX leaders (no recording).
# First connection writes the OMX factory calibration automatically.
set -euo pipefail
cd "$(dirname "$0")/.."
source "${CONFIG:-scripts/config_top.sh}"

uv run lerobot-teleoperate \
  "${ROBOT_ARGS[@]}" \
  "${TELEOP_ARGS[@]}" \
  --fps="${CONTROL_FPS}" \
  --display_data=false \
  "$@"
