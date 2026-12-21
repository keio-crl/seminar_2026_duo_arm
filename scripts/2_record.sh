#!/usr/bin/env bash
# Record teleoperation episodes at FPS (5 Hz), cameras downscaled by IMAGE_DOWNSCALE.
# Keys: right arrow = end episode / reset early, left arrow = re-record, Esc = stop.
# Extra args are passed through, e.g. `--resume=true` or `--dataset.push_to_hub=true`.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/config.sh

uv run lerobot-record \
  "${ROBOT_ARGS[@]}" \
  "${TELEOP_ARGS[@]}" \
  --dataset.repo_id="${DATASET_REPO_ID}" \
  --dataset.single_task="${TASK}" \
  --dataset.fps="${FPS}" \
  --dataset.num_episodes=50 \
  --dataset.episode_time_s=30 \
  --dataset.reset_time_s=10 \
  --dataset.push_to_hub=false \
  --display_data=true \
  "$@"
