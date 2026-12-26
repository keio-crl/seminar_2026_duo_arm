# Settings shared by both camera setups. Do not source this file directly: the scripts source
# scripts/config_top.sh (default) or scripts/config_wrist.sh, which set USE_WRIST_CAMS, CAMERA_SETUP
# and the camera indices first.
# Pick one with CONFIG, e.g. `CONFIG=scripts/config_wrist.sh scripts/2_record.sh`.
# Find serial ports with `uv run lerobot-find-port` and cameras with `uv run lerobot-find-cameras opencv`.

# --- Serial ports (macOS: /dev/tty.usbmodem*, Linux: /dev/ttyACM*) ---
LEADER_LEFT_PORT="/dev/tty.usbmodem1101"
LEADER_RIGHT_PORT="/dev/tty.usbmodem1201"
FOLLOWER_LEFT_PORT="/dev/tty.usbmodem1301"
FOLLOWER_RIGHT_PORT="/dev/tty.usbmodem1401"

# Calibration files: ~/.cache/huggingface/lerobot/calibration/{robots/omx_follower,teleoperators/omx_leader}/<id>_{left,right}.json
ROBOT_ID="duo_omx_follower"
TELEOP_ID="duo_omx_leader"

# --- Camera: captured at native size, then downscaled by IMAGE_DOWNSCALE per side inside the robot ---
# 640x480 / 4 -> 160x120 is what gets recorded AND what the policy sees at inference.
# Observation keys: top (overhead), plus left_wrist / right_wrist when USE_WRIST_CAMS=1.
# OpenCV on macOS numbers cameras in the order of their unique ID string, NOT the order shown by
# `ffmpeg -list_devices` / System Information. USB cameras' IDs encode the USB port, so indices stay the same
# only while the same cameras are connected to the same ports: unplugging one renumbers the others.
# That is why TOP_CAM_INDEX (and LEFT/RIGHT_WRIST_CAM_INDEX) are set per setup in config_top.sh / config_wrist.sh.
# Check with `uv run lerobot-find-cameras opencv` after changing the wiring.
USE_WRIST_CAMS="${USE_WRIST_CAMS:-0}"   # set by config_top.sh (0) / config_wrist.sh (1)
CAM_WIDTH=640
CAM_HEIGHT=480
CAM_FPS=30
IMAGE_DOWNSCALE=4

# --- Rates ---
# CONTROL_FPS: rate at which the follower is commanded (teleoperate, record, rollout). High = smooth motion.
# FPS: dataset / policy rate. Recording runs at CONTROL_FPS, then scripts/subsample_dataset.py keeps every
#      (CONTROL_FPS / FPS)-th frame. At inference the policy runs at FPS and lerobot-rollout interpolates
#      its actions up to CONTROL_FPS (--interpolation_multiplier). CONTROL_FPS must be a multiple of FPS.
CONTROL_FPS=30
FPS=5
INTERP=$((CONTROL_FPS / FPS))
if (( CONTROL_FPS % FPS )); then echo "CONTROL_FPS must be a multiple of FPS" >&2; exit 1; fi

# --- Dataset / policy ---
# Choose these on the command line, not here: `DATASET=pick_cup TASK="Pick up the cup" scripts/2_record.sh`.
# Use the same DATASET (and CONFIG) for record, subsample, train and rollout.
# Everything stays on this machine under LEROBOT_HOME/local/; nothing is pushed to the Hugging Face Hub.
DATASET="${DATASET:-duo_omx_task}"
TASK="${TASK:-Pick up the object with both arms}"
if [[ ! "${DATASET}" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
  echo "DATASET must contain only letters, digits, '.', '_' and '-': ${DATASET}" >&2; exit 1
fi
LEROBOT_HOME="${HF_LEROBOT_HOME:-${HF_HOME:-$HOME/.cache/huggingface}/lerobot}"
DATASET_NAME="${DATASET}_${CAMERA_SETUP}"   # per camera setup, so datasets/policies never mix
RAW_DATASET_REPO_ID="local/${DATASET_NAME}_${CONTROL_FPS}fps"   # recorded by 2_record.sh
DATASET_REPO_ID="local/${DATASET_NAME}"                         # FPS copy used for training
POLICY_DIR="${POLICY_DIR:-outputs/train/act_${DATASET_NAME}}"

cam() { echo "{type: opencv, index_or_path: $1, width: ${CAM_WIDTH}, height: ${CAM_HEIGHT}, fps: ${CAM_FPS}}"; }
TOP_CAMERAS="{ top: $(cam "${TOP_CAM_INDEX}") }"

# Robot / teleop arguments shared by teleoperate, record and rollout.
# Recording and inference MUST use the same robot args (camera names, sizes, image_downscale),
# otherwise the policy receives images of a different shape than it was trained on.
ROBOT_ARGS=(
  --robot.type=bi_omx_follower
  --robot.id="${ROBOT_ID}"
  --robot.left_arm_config.port="${FOLLOWER_LEFT_PORT}"
  --robot.right_arm_config.port="${FOLLOWER_RIGHT_PORT}"
  --robot.cameras="${TOP_CAMERAS}"
  --robot.image_downscale="${IMAGE_DOWNSCALE}"
  # Recommended for OMX (no mechanical-range limit by default). Measure your arm, e.g.:
  # --robot.left_arm_config.joint_limits="{shoulder_lift: [-64.0, 43.0]}"
)

if [[ "${USE_WRIST_CAMS}" == 1 ]]; then
  LEFT_ARM_CAMERAS="{ wrist: $(cam "${LEFT_WRIST_CAM_INDEX}") }"
  RIGHT_ARM_CAMERAS="{ wrist: $(cam "${RIGHT_WRIST_CAM_INDEX}") }"
  ROBOT_ARGS+=(
    --robot.left_arm_config.cameras="${LEFT_ARM_CAMERAS}"
    --robot.right_arm_config.cameras="${RIGHT_ARM_CAMERAS}"
  )
fi

TELEOP_ARGS=(
  --teleop.type=bi_omx_leader
  --teleop.id="${TELEOP_ID}"
  --teleop.left_arm_config.port="${LEADER_LEFT_PORT}"
  --teleop.right_arm_config.port="${LEADER_RIGHT_PORT}"
)
