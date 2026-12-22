#!/usr/bin/env bash
# Train ACT on the recorded dataset. Training reads the dataset only; no robot code is involved.
# Normalization stats and the pre/post-processor pipelines are saved with each checkpoint
# and reloaded automatically by lerobot-rollout.
set -euo pipefail
cd "$(dirname "$0")/.."
source "${CONFIG:-scripts/config_top.sh}"

# ACT's default chunk_size=100 was meant for 50 Hz (~2 s). At 5 Hz, 100 steps would be 20 s,
# so use 10 steps (~2 s) by default. Tune CHUNK_SIZE for your task.
CHUNK_SIZE="${CHUNK_SIZE:-10}"

# Device: cuda on Linux/NVIDIA, mps on Apple Silicon.
DEVICE="${DEVICE:-mps}"

uv run lerobot-train \
  --dataset.repo_id="${DATASET_REPO_ID}" \
  --policy.type=act \
  --policy.chunk_size="${CHUNK_SIZE}" \
  --policy.n_action_steps="${CHUNK_SIZE}" \
  --policy.device="${DEVICE}" \
  --policy.push_to_hub=false \
  --output_dir="${POLICY_DIR}" \
  --job_name="act_${DATASET_NAME}" \
  --batch_size=8 \
  --steps=100000 \
  --save_freq=10000 \
  --trackio.push_to_hub=false \
  "$@"
