#!/usr/bin/env bash
# Convert the CONTROL_FPS (30 Hz) recording into the FPS (5 Hz) dataset used for training.
# Re-run after recording more episodes: the output dataset is rebuilt from scratch.
set -euo pipefail
cd "$(dirname "$0")/.."
source "${CONFIG:-scripts/config_top.sh}"

DST_ROOT="${HF_LEROBOT_HOME:-$HOME/.cache/huggingface/lerobot}/${DATASET_REPO_ID}"
if [[ -e "${DST_ROOT}" ]]; then
  echo "Removing previous ${DATASET_REPO_ID} at ${DST_ROOT}"
  rm -rf "${DST_ROOT}"
fi

uv run python scripts/subsample_dataset.py \
  --src="${RAW_DATASET_REPO_ID}" \
  --dst="${DATASET_REPO_ID}" \
  --fps="${FPS}" \
  "$@"
