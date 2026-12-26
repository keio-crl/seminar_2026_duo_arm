#!/usr/bin/env bash
# Convert the CONTROL_FPS (30 Hz) recording into the FPS (5 Hz) dataset used for training.
# Re-run after recording more episodes: the output dataset is rebuilt from scratch, and the
# previous one is replaced only after the conversion has succeeded.
set -euo pipefail
cd "$(dirname "$0")/.."
source "${CONFIG:-scripts/config_top.sh}"

uv run python scripts/subsample_dataset.py \
  --src="${RAW_DATASET_REPO_ID}" \
  --dst="${DATASET_REPO_ID}" \
  --fps="${FPS}" \
  "$@"
