# Settings shared by both camera setups. Do not source this file directly: the scripts source
# scripts/config_top.sh (default) or scripts/config_wrist.sh, which set USE_WRIST_CAMS and DATASET_NAME first.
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
# as long as each camera stays in the same port. Check with `uv run lerobot-find-cameras opencv`.
# Current wiring: 0 = Innomaker @0x01110000 (stalled repeatedly), 1 = Innomaker @0x01120000, 2 = C615,
# 3 = MacBook built-in camera, 4 = iPhone.
USE_WRIST_CAMS="${USE_WRIST_CAMS:-0}"   # set by config_top.sh (0) / config_wrist.sh (1)
TOP_CAM_INDEX=2          # HD Webcam C615
LEFT_WRIST_CAM_INDEX=0   # Innomaker; left/right not verified
RIGHT_WRIST_CAM_INDEX=1  # Innomaker; left/right not verified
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
HF_USER="${HF_USER:-local}"            # set to your Hugging Face user to push to the Hub
DATASET_NAME="${DATASET_NAME:-duo_omx_task}"   # set per camera setup, so datasets/policies never mix
RAW_DATASET_REPO_ID="${HF_USER}/${DATASET_NAME}_${CONTROL_FPS}fps"   # recorded by 2_record.sh
DATASET_REPO_ID="${HF_USER}/${DATASET_NAME}"                         # FPS copy used for training
TASK="Pick up the object with both arms"
POLICY_DIR="${POLICY_DIR:-outputs/train/act_${DATASET_NAME}}"

cam() { echo "{type: opencv, index_or_path: $1, width: ${CAM_WIDTH}, height: ${CAM_HEIGHT}, fps: ${CAM_FPS}}"; }
TOP_CAMERAS="{ top: $(cam "${TOP_CAM_INDEX}") }"
LEFT_ARM_CAMERAS="{ wrist: $(cam "${LEFT_WRIST_CAM_INDEX}") }"
RIGHT_ARM_CAMERAS="{ wrist: $(cam "${RIGHT_WRIST_CAM_INDEX}") }"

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
