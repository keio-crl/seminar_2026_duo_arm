#!/usr/bin/env bash
# Record teleoperation episodes at CONTROL_FPS (30 Hz, smooth teleop) into RAW_DATASET_REPO_ID.
# Then run scripts/2b_subsample.sh to make the FPS (5 Hz) dataset used for training.
# Keys: right arrow = end episode / reset early, left arrow = re-record, Esc = stop.
# Extra args are passed through, e.g. `--resume=true` or `--dataset.push_to_hub=true`.
set -euo pipefail
cd "$(dirname "$0")/.."
source "${CONFIG:-scripts/config_top.sh}"

uv run lerobot-record \
  "${ROBOT_ARGS[@]}" \
  "${TELEOP_ARGS[@]}" \
  --dataset.repo_id="${RAW_DATASET_REPO_ID}" \
  --dataset.single_task="${TASK}" \
  --dataset.fps="${CONTROL_FPS}" \
  --dataset.num_episodes=50 \
  --dataset.episode_time_s=30 \
  --dataset.reset_time_s=10 \
  --dataset.push_to_hub=false \
  --display_data=false \
  "$@"
