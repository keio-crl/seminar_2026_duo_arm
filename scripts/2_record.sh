#!/usr/bin/env bash
# Record teleoperation episodes at CONTROL_FPS (30 Hz, smooth teleop) into RAW_DATASET_REPO_ID.
# Then run scripts/2b_subsample.sh to make the FPS (5 Hz) dataset used for training.
# Keys: right arrow = end episode / reset early, left arrow = re-record, Esc = stop.
# Choose what to record with environment variables (defaults in brackets); no config file needs editing:
#   DATASET [duo_omx_task]  dataset name; the camera setup and fps are appended (pick_cup -> pick_cup_top_30fps)
#   TASK                    task description stored with every frame
#   NUM_EPISODES [50]  EPISODE_TIME_S [30]  RESET_TIME_S [10]
#   e.g. DATASET=pick_cup TASK="Pick up the cup" NUM_EPISODES=20 scripts/2_record.sh
# The dataset is stored locally only. To add episodes to an existing one, append --resume=true.
# Other args are passed to lerobot-record.
set -euo pipefail
cd "$(dirname "$0")/.."
source "${CONFIG:-scripts/config_top.sh}"

RAW_ROOT="${LEROBOT_HOME}/${RAW_DATASET_REPO_ID}"
if [[ -e "${RAW_ROOT}" && " $* " != *" --resume=true "* ]]; then
  echo "${RAW_ROOT} already exists. Choose another DATASET, or append --resume=true to add episodes." >&2
  echo "If the last run failed before saving any episode (e.g. the robot did not connect), delete that folder first." >&2
  exit 1
fi
echo "Recording to ${RAW_ROOT}"
echo "Task: ${TASK}"

# no_stamp: without it lerobot-record appends a date-time to the name and 2b_subsample.sh cannot find the dataset.
uv run lerobot-record \
  "${ROBOT_ARGS[@]}" \
  "${TELEOP_ARGS[@]}" \
  --dataset.repo_id="${RAW_DATASET_REPO_ID}" \
  --dataset.single_task="${TASK}" \
  --dataset.fps="${CONTROL_FPS}" \
  --dataset.num_episodes="${NUM_EPISODES:-50}" \
  --dataset.episode_time_s="${EPISODE_TIME_S:-30}" \
  --dataset.reset_time_s="${RESET_TIME_S:-10}" \
  --dataset.no_stamp=true \
  --dataset.push_to_hub=false \
  --display_data=false \
  "$@"
