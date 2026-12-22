# Camera setup: overhead camera + one wrist camera per arm (top, left_wrist, right_wrist).
# Use with CONFIG=scripts/config_wrist.sh. Its datasets and policies are named *_wrist and only work with this setup.
USE_WRIST_CAMS=1
DATASET_NAME="duo_omx_task_wrist"
source scripts/config.sh
