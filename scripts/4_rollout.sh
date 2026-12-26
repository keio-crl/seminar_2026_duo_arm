#!/usr/bin/env bash
# Run the trained ACT policy on the bimanual OMX follower.
#
#   scripts/4_rollout.sh            # autonomous run, no recording (base strategy)
#   scripts/4_rollout.sh eval       # record evaluation episodes to local/rollout_${DATASET_NAME}_<date-time>
#
# Preprocessing that matches training:
#   - images: the same ROBOT_ARGS (camera name, size, image_downscale) as recording, so the robot returns
#     160x120 frames exactly like the dataset;
#   - state/action normalization, tensor conversion and device: the policy_preprocessor /
#     policy_postprocessor saved in the checkpoint, loaded by lerobot-rollout;
#   - rates: --fps equals the dataset fps (5 Hz), so one ACT step = one dataset frame; the robot is
#     commanded at CONTROL_FPS (30 Hz) by linearly interpolating between policy actions.
set -euo pipefail
cd "$(dirname "$0")/.."
source "${CONFIG:-scripts/config_top.sh}"

POLICY_PATH="${POLICY_PATH:-${POLICY_DIR}/checkpoints/last/pretrained_model}"
DEVICE="${DEVICE:-mps}"
MODE="${1:-base}"
[[ $# -gt 0 ]] && shift

COMMON=(
  "${ROBOT_ARGS[@]}"
  --policy.path="${POLICY_PATH}"
  --device="${DEVICE}"
  --fps="${FPS}"
  --interpolation_multiplier="${INTERP}"
  --task="${TASK}"
)

case "${MODE}" in
  base)
    uv run lerobot-rollout \
      "${COMMON[@]}" \
      --strategy.type=base \
      --duration=60 \
      "$@"
    ;;
  eval)
    uv run lerobot-rollout \
      "${COMMON[@]}" \
      --strategy.type=episodic \
      --dataset.repo_id="local/rollout_${DATASET_NAME}" \
      --dataset.single_task="${TASK}" \
      --dataset.fps="${FPS}" \
      --dataset.num_episodes=10 \
      --dataset.episode_time_s=30 \
      --dataset.reset_time_s=10 \
      --dataset.push_to_hub=false \
      "$@"
    ;;
  *)
    echo "usage: $0 [base|eval] [extra lerobot-rollout args]" >&2
    exit 1
    ;;
esac
